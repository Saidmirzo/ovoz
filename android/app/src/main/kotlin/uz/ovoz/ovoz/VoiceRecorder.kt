package uz.ovoz.ovoz

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import java.io.File
import kotlin.math.log10
import kotlin.math.sqrt

/**
 * Records 16 kHz mono speech and compresses it on the fly (Opus/OGG or AAC/M4A, see [SpeechEncoder]).
 * Works on raw PCM, so it can emit a loudness level (0..1) for animations and detect silence exactly.
 */
class VoiceRecorder(private val base: File, private val onLevel: (Float) -> Unit) {
    private val sampleRate = SpeechEncoder.SAMPLE_RATE
    @Volatile private var running = false
    private var thread: Thread? = null
    private var record: AudioRecord? = null
    private var encoder: SpeechEncoder? = null
    private val main = Handler(Looper.getMainLooper())
    var startedAt = 0L
        private set
    /** Loudest level seen (0..1) — used to skip silent recordings. */
    @Volatile var peakLevel = 0f
        private set
    /** The compressed output file (available after [start]). */
    val file: File get() = encoder!!.file

    @SuppressLint("MissingPermission")
    fun start() {
        val minBuf = AudioRecord.getMinBufferSize(sampleRate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val rec = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION, sampleRate,
            AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(minBuf, sampleRate),
        )
        if (rec.state != AudioRecord.STATE_INITIALIZED) {
            rec.release()
            throw IllegalStateException("Mikrofonni ochib bo‘lmadi")
        }
        val enc = SpeechEncoder.create(base)
        encoder = enc
        record = rec
        rec.startRecording()
        running = true
        startedAt = System.currentTimeMillis()
        peakLevel = 0f
        thread = Thread {
            val buf = ShortArray(1024)
            var lastEmit = 0L
            try {
                while (running) {
                    val n = rec.read(buf, 0, buf.size)
                    if (n <= 0) continue
                    enc.feed(buf, n)
                    val now = System.currentTimeMillis()
                    if (now - lastEmit > 40) {
                        lastEmit = now
                        var sum = 0.0
                        for (i in 0 until n) { val v = buf[i].toDouble(); sum += v * v }
                        val rms = sqrt(sum / n)
                        val db = if (rms < 1) -90.0 else 20 * log10(rms / 32768.0)
                        val level = ((db + 55) / 45).coerceIn(0.0, 1.0).toFloat()
                        if (level > peakLevel) peakLevel = level
                        main.post { onLevel(level) }
                    }
                }
            } finally {
                enc.finish()
            }
        }.also { it.start() }
    }

    /** Stops, finalises the file and returns the duration in ms. */
    fun stop(): Long {
        val dur = System.currentTimeMillis() - startedAt
        running = false
        try { record?.stop() } catch (_: Exception) {}
        thread?.join(3000)
        record?.release()
        record = null
        return dur
    }
}
