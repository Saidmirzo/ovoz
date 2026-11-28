package uz.ovoz.ovoz

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import java.io.File
import java.io.FileOutputStream
import java.io.RandomAccessFile
import kotlin.math.log10
import kotlin.math.sqrt

/**
 * Records 16 kHz mono 16-bit PCM straight into a WAV file — lossless and the format
 * speech models handle best. Emits a normalised loudness level (0..1) for animations.
 */
class WavRecorder(private val file: File, private val onLevel: (Float) -> Unit) {
    private val sampleRate = 16000
    @Volatile private var running = false
    private var thread: Thread? = null
    private var record: AudioRecord? = null
    private val main = Handler(Looper.getMainLooper())
    var startedAt = 0L
        private set
    private var dataBytes = 0L
    /** Loudest level seen (0..1) — used to skip silent recordings. */
    @Volatile var peakLevel = 0f
        private set

    @SuppressLint("MissingPermission")
    fun start() {
        val minBuf = AudioRecord.getMinBufferSize(sampleRate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val bufSize = maxOf(minBuf, sampleRate) // ~0.5s
        val rec = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION, sampleRate,
            AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, bufSize,
        )
        if (rec.state != AudioRecord.STATE_INITIALIZED) {
            rec.release()
            throw IllegalStateException("Mikrofonni ochib bo‘lmadi")
        }
        record = rec
        rec.startRecording()
        running = true
        startedAt = System.currentTimeMillis()
        dataBytes = 0
        peakLevel = 0f
        thread = Thread {
            val out = FileOutputStream(file)
            out.write(ByteArray(44)) // header placeholder
            val buf = ShortArray(1024)
            val bytes = ByteArray(2048)
            var lastEmit = 0L
            while (running) {
                val n = rec.read(buf, 0, buf.size)
                if (n <= 0) continue
                var sum = 0.0
                for (i in 0 until n) {
                    val v = buf[i].toInt()
                    sum += (v * v).toDouble()
                    bytes[i * 2] = (v and 0xff).toByte()
                    bytes[i * 2 + 1] = ((v shr 8) and 0xff).toByte()
                }
                out.write(bytes, 0, n * 2)
                dataBytes += n * 2
                val now = System.currentTimeMillis()
                if (now - lastEmit > 40) {
                    lastEmit = now
                    val rms = sqrt(sum / n)
                    val db = if (rms < 1) -90.0 else 20 * log10(rms / 32768.0)
                    val level = ((db + 55) / 45).coerceIn(0.0, 1.0).toFloat()
                    if (level > peakLevel) peakLevel = level
                    main.post { onLevel(level) }
                }
            }
            out.close()
            writeHeader()
        }.also { it.start() }
    }

    /** Stops and returns duration in ms. */
    fun stop(): Long {
        val dur = System.currentTimeMillis() - startedAt
        running = false
        try { record?.stop() } catch (_: Exception) {}
        thread?.join(1500)
        record?.release()
        record = null
        return dur
    }

    private fun writeHeader() {
        val total = dataBytes
        RandomAccessFile(file, "rw").use { f ->
            val h = java.nio.ByteBuffer.allocate(44).order(java.nio.ByteOrder.LITTLE_ENDIAN)
            h.put("RIFF".toByteArray()); h.putInt((36 + total).toInt()); h.put("WAVE".toByteArray())
            h.put("fmt ".toByteArray()); h.putInt(16); h.putShort(1); h.putShort(1)
            h.putInt(sampleRate); h.putInt(sampleRate * 2); h.putShort(2); h.putShort(16)
            h.put("data".toByteArray()); h.putInt(total.toInt())
            f.seek(0); f.write(h.array())
        }
    }
}
