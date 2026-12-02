package uz.ovoz.ovoz

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Build
import java.io.File
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Compresses 16 kHz mono PCM for upload.
 *  - Android 10+: Opus in OGG at 24 kbps (~3 KB/s, about 10× smaller than WAV, speech stays transparent).
 *  - Android 7–9: AAC-LC in M4A at 32 kbps (~4 KB/s).
 *  - If no hardware/software encoder is available: plain WAV (lossless fallback).
 */
abstract class SpeechEncoder(val file: File) {
    abstract fun feed(pcm: ShortArray, n: Int)
    abstract fun finish()

    companion object {
        const val SAMPLE_RATE = 16000

        /** Extension (without dot) the next recording will use. */
        fun preferredExt(): String = if (Build.VERSION.SDK_INT >= 29) "ogg" else "m4a"

        fun create(base: File, ext: String = preferredExt()): SpeechEncoder {
            return try {
                CodecEncoder(File(base.path + "." + ext), opus = ext == "ogg")
            } catch (e: Exception) {
                WavEncoder(File(base.path + ".wav"))
            }
        }

        fun mimeFor(f: File): String = when (f.extension.lowercase()) {
            "ogg", "opus" -> "audio/ogg"
            "m4a", "mp4", "aac" -> "audio/aac"
            "mp3" -> "audio/mp3"
            "flac" -> "audio/flac"
            else -> "audio/wav"
        }

        /** Re-encodes a 16 kHz mono 16-bit WAV (debug test hook). */
        fun encodeWav(src: File, base: File, ext: String = preferredExt()): File {
            val bytes = src.readBytes()
            val enc = create(base, ext)
            val bb = ByteBuffer.wrap(bytes, 44, bytes.size - 44).order(ByteOrder.LITTLE_ENDIAN)
            val buf = ShortArray(1024)
            while (bb.remaining() >= 2) {
                var n = 0
                while (n < buf.size && bb.remaining() >= 2) buf[n++] = bb.short
                enc.feed(buf, n)
            }
            enc.finish()
            return enc.file
        }
    }
}

private class CodecEncoder(file: File, private val opus: Boolean) : SpeechEncoder(file) {
    private val codec: MediaCodec
    private val muxer: MediaMuxer
    private val info = MediaCodec.BufferInfo()
    private var track = -1
    private var muxing = false
    private var samples = 0L
    private var byteBuf = ByteArray(0)

    init {
        val mime = if (opus) MediaFormat.MIMETYPE_AUDIO_OPUS else MediaFormat.MIMETYPE_AUDIO_AAC
        val fmt = MediaFormat.createAudioFormat(mime, SAMPLE_RATE, 1).apply {
            setInteger(MediaFormat.KEY_BIT_RATE, if (opus) 24000 else 32000)
            setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
            if (!opus) setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
        }
        codec = MediaCodec.createEncoderByType(mime)
        try {
            codec.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
        } catch (e: Exception) {
            codec.release(); throw e
        }
        muxer = MediaMuxer(file.path,
            if (opus && Build.VERSION.SDK_INT >= 29) MediaMuxer.OutputFormat.MUXER_OUTPUT_OGG
            else MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    }

    override fun feed(pcm: ShortArray, n: Int) {
        if (byteBuf.size < n * 2) byteBuf = ByteArray(n * 2)
        for (i in 0 until n) {
            val v = pcm[i].toInt()
            byteBuf[i * 2] = (v and 0xff).toByte()
            byteBuf[i * 2 + 1] = ((v shr 8) and 0xff).toByte()
        }
        var off = 0
        val total = n * 2
        while (off < total) {
            val idx = codec.dequeueInputBuffer(10_000)
            if (idx < 0) { drain(false); continue }
            val ib = codec.getInputBuffer(idx)!!
            ib.clear()
            val len = minOf(ib.remaining(), total - off)
            ib.put(byteBuf, off, len)
            codec.queueInputBuffer(idx, 0, len, samples * 1_000_000L / SAMPLE_RATE, 0)
            samples += len / 2
            off += len
            drain(false)
        }
    }

    override fun finish() {
        try {
            // 250 ms of silence pushes the encoder's look-ahead out, so the last spoken syllable is never clipped.
            feed(ShortArray(SAMPLE_RATE / 4), SAMPLE_RATE / 4)
            var idx: Int
            do { idx = codec.dequeueInputBuffer(10_000); if (idx < 0) drain(false) } while (idx < 0)
            codec.queueInputBuffer(idx, 0, 0, samples * 1_000_000L / SAMPLE_RATE, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            drain(true)
        } finally {
            try { codec.stop() } catch (_: Exception) {}
            codec.release()
            try { if (muxing) muxer.stop() } catch (_: Exception) {}
            muxer.release()
        }
    }

    private fun drain(eos: Boolean) {
        val deadline = System.currentTimeMillis() + 3000
        while (true) {
            val idx = codec.dequeueOutputBuffer(info, if (eos) 10_000 else 0)
            when {
                idx == MediaCodec.INFO_TRY_AGAIN_LATER -> if (!eos || System.currentTimeMillis() > deadline) return
                idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    track = muxer.addTrack(codec.outputFormat); muxer.start(); muxing = true
                }
                idx >= 0 -> {
                    val ob = codec.getOutputBuffer(idx)!!
                    val config = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                    if (!config && info.size > 0 && muxing) {
                        ob.position(info.offset); ob.limit(info.offset + info.size)
                        muxer.writeSampleData(track, ob, info)
                    }
                    codec.releaseOutputBuffer(idx, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                }
            }
        }
    }
}

private class WavEncoder(file: File) : SpeechEncoder(file) {
    private val out = FileOutputStream(file).apply { write(ByteArray(44)) }
    private var dataBytes = 0L
    private var bytes = ByteArray(0)

    override fun feed(pcm: ShortArray, n: Int) {
        if (bytes.size < n * 2) bytes = ByteArray(n * 2)
        for (i in 0 until n) {
            val v = pcm[i].toInt()
            bytes[i * 2] = (v and 0xff).toByte()
            bytes[i * 2 + 1] = ((v shr 8) and 0xff).toByte()
        }
        out.write(bytes, 0, n * 2)
        dataBytes += n * 2
    }

    override fun finish() {
        out.close()
        RandomAccessFile(file, "rw").use { f ->
            val h = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
            h.put("RIFF".toByteArray()); h.putInt((36 + dataBytes).toInt()); h.put("WAVE".toByteArray())
            h.put("fmt ".toByteArray()); h.putInt(16); h.putShort(1); h.putShort(1)
            h.putInt(SAMPLE_RATE); h.putInt(SAMPLE_RATE * 2); h.putShort(2); h.putShort(16)
            h.put("data".toByteArray()); h.putInt(dataBytes.toInt())
            f.seek(0); f.write(h.array())
        }
    }
}
