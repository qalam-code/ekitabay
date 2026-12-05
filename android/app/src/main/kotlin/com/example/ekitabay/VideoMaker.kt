package com.example.ekitabay

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.max
import kotlin.math.min

/**
 * Vidéo de partage : une image fixe (le verset) + un son (récitation, ou la
 * voix de l'utilisateur), en MP4 (H.264 + AAC), avec les codecs du téléphone.
 * Aucune bibliothèque ajoutée : l'APK reste léger.
 */
object VideoMaker {
    // 30 images/s, comme une vidéo ordinaire : avec une cadence très basse,
    // le statut WhatsApp réencode la vidéo en tout petit (texte illisible).
    // Les images répétées ne coûtent presque rien (seuls les changements sont codés).
    private const val FPS = 30
    private const val TIMEOUT = 10_000L

    private class Sample(val data: ByteArray, val ptsUs: Long, val flags: Int)

    /**
     * Fabrique [outPath] ; [startMs]..[endMs] découpe le son (0 = tout).
     * La première image est montrée pendant le son ; s'il y en a une seconde
     * (la traduction), elle suit pendant [tailMs], en silence.
     * Renvoie la durée en ms.
     */
    fun make(imagePaths: List<String>, audioPath: String, startMs: Long, endMs: Long, tailMs: Long, outPath: String): Long {
        val raw = if (audioPath.lowercase().endsWith(".wav")) readWav(audioPath, startMs, endMs)
        else decode(audioPath, startMs, endMs)
        if (raw.bytes.isEmpty()) throw IllegalStateException("Son vide")
        val frameBytes = 2 * raw.channels
        val soundUs = raw.bytes.size.toLong() / frameBytes * 1_000_000L / raw.sampleRate
        val tail = if (imagePaths.size > 1 && tailMs > 0) {
            (tailMs * raw.sampleRate / 1000).toInt() * frameBytes
        } else 0
        val pcm = if (tail > 0) Pcm(raw.bytes + ByteArray(tail), raw.sampleRate, raw.channels) else raw
        val (audioFormat, audioSamples) = encodeAac(pcm)
        val durationUs = pcm.bytes.size.toLong() / frameBytes * 1_000_000L / pcm.sampleRate
        val imagePath = imagePaths.first()
        val secondPath = if (tail > 0) imagePaths[1] else null

        File(outPath).delete()
        val muxer = MediaMuxer(outPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            encodeVideo(imagePath, secondPath, soundUs, durationUs, muxer, audioFormat, audioSamples)
        } finally {
            try { muxer.stop() } catch (_: Exception) {}
            muxer.release()
        }
        return durationUs / 1000
    }

    // --- son ---

    private class Pcm(val bytes: ByteArray, val sampleRate: Int, val channels: Int)

    /** WAV PCM 16 bits (voix enregistrée dans l'application). */
    private fun readWav(path: String, startMs: Long, endMs: Long): Pcm {
        val f = RandomAccessFile(path, "r")
        f.use {
            val all = ByteArray(f.length().toInt())
            f.readFully(all)
            val b = ByteBuffer.wrap(all).order(ByteOrder.LITTLE_ENDIAN)
            var pos = 12
            var channels = 1
            var rate = 16000
            var dataStart = -1
            var dataLen = 0
            while (pos + 8 <= all.size) {
                val id = String(all, pos, 4)
                val len = b.getInt(pos + 4)
                if (id == "fmt ") {
                    channels = b.getShort(pos + 10).toInt()
                    rate = b.getInt(pos + 12)
                } else if (id == "data") {
                    dataStart = pos + 8
                    dataLen = min(len, all.size - dataStart)
                    break
                }
                pos += 8 + len + (len and 1)
            }
            if (dataStart < 0) throw IllegalStateException("WAV invalide")
            val frame = 2 * channels
            var from = (startMs * rate / 1000 * frame).toInt()
            var to = if (endMs > 0) (endMs * rate / 1000 * frame).toInt() else dataLen
            from = from.coerceIn(0, dataLen); to = to.coerceIn(from, dataLen)
            return Pcm(all.copyOfRange(dataStart + from, dataStart + to), rate, channels)
        }
    }

    /** Fichier compressé (mp3 de la sourate) : décodé, puis découpé au verset. */
    private fun decode(path: String, startMs: Long, endMs: Long): Pcm {
        val ex = MediaExtractor()
        ex.setDataSource(path)
        var track = -1
        for (i in 0 until ex.trackCount) {
            if (ex.getTrackFormat(i).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) { track = i; break }
        }
        if (track < 0) throw IllegalStateException("Pas de piste audio")
        ex.selectTrack(track)
        val format = ex.getTrackFormat(track)
        val startUs = startMs * 1000
        val endUs = if (endMs > 0) endMs * 1000 else Long.MAX_VALUE
        ex.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
        val dec = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
        dec.configure(format, null, null, 0)
        dec.start()
        var rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        var channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        val out = ByteArrayOutputStream()
        val info = MediaCodec.BufferInfo()
        var inputDone = false
        var outputDone = false
        try {
            while (!outputDone) {
                if (!inputDone) {
                    val i = dec.dequeueInputBuffer(TIMEOUT)
                    if (i >= 0) {
                        val buf = dec.getInputBuffer(i)!!
                        val n = ex.readSampleData(buf, 0)
                        if (n < 0 || ex.sampleTime > endUs + 200_000) {
                            dec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            dec.queueInputBuffer(i, 0, n, ex.sampleTime, 0)
                            ex.advance()
                        }
                    }
                }
                val o = dec.dequeueOutputBuffer(info, TIMEOUT)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    rate = dec.outputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    channels = dec.outputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                } else if (o >= 0) {
                    if (info.size > 0) {
                        val buf = dec.getOutputBuffer(o)!!
                        val chunk = ByteArray(info.size)
                        buf.position(info.offset)
                        buf.get(chunk)
                        // garder seulement la partie du verset (au niveau de l'échantillon)
                        val frame = 2 * channels
                        val n = chunk.size / frame
                        val t0 = info.presentationTimeUs
                        for (k in 0 until n) {
                            val t = t0 + k * 1_000_000L / rate
                            if (t >= startUs && t < endUs) out.write(chunk, k * frame, frame)
                        }
                    }
                    dec.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outputDone = true
                }
            }
        } finally {
            dec.stop(); dec.release(); ex.release()
        }
        return Pcm(out.toByteArray(), rate, channels)
    }

    private fun encodeAac(pcm: Pcm): Pair<MediaFormat, List<Sample>> {
        val fmt = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, pcm.sampleRate, pcm.channels)
        fmt.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
        fmt.setInteger(MediaFormat.KEY_BIT_RATE, 128_000)
        fmt.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
        val enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        enc.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        enc.start()
        val samples = ArrayList<Sample>()
        var outFormat: MediaFormat? = null
        val info = MediaCodec.BufferInfo()
        val frame = 2 * pcm.channels
        var fed = 0
        var inputDone = false
        var outputDone = false
        try {
            while (!outputDone) {
                if (!inputDone) {
                    val i = enc.dequeueInputBuffer(TIMEOUT)
                    if (i >= 0) {
                        val buf = enc.getInputBuffer(i)!!
                        buf.clear()
                        val n = min(buf.remaining() / frame * frame, pcm.bytes.size - fed)
                        val pts = fed.toLong() / frame * 1_000_000L / pcm.sampleRate
                        if (n <= 0) {
                            enc.queueInputBuffer(i, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            buf.put(pcm.bytes, fed, n)
                            enc.queueInputBuffer(i, 0, n, pts, 0)
                            fed += n
                        }
                    }
                }
                val o = enc.dequeueOutputBuffer(info, TIMEOUT)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    outFormat = enc.outputFormat
                } else if (o >= 0) {
                    if (info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                        val buf = enc.getOutputBuffer(o)!!
                        val data = ByteArray(info.size)
                        buf.position(info.offset)
                        buf.get(data)
                        samples.add(Sample(data, info.presentationTimeUs, info.flags))
                    }
                    enc.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outputDone = true
                }
            }
        } finally {
            enc.stop(); enc.release()
        }
        return Pair(outFormat ?: throw IllegalStateException("Encodeur audio"), samples)
    }

    // --- image ---

    private class Yuv(val w: Int, val h: Int, val y: ByteArray, val u: ByteArray, val v: ByteArray)

    private fun encodeVideo(
        imagePath: String,
        secondPath: String?,
        switchUs: Long,
        durationUs: Long,
        muxer: MediaMuxer,
        audioFormat: MediaFormat,
        audioSamples: List<Sample>,
    ) {
        val first = toYuv(imagePath, null)
        val second = secondPath?.let { toYuv(it, first) }
        val w = first.w
        val h = first.h

        val fmt = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, w, h)
        fmt.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
        // Débit élevé : assez de données pour un texte fin et net (arabe vocalisé).
        fmt.setInteger(MediaFormat.KEY_BIT_RATE, min(12_000_000, max(6_000_000, w * h * 4)))
        fmt.setInteger(MediaFormat.KEY_BITRATE_MODE, MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_VBR)
        fmt.setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
        fmt.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        val enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        enc.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        enc.start()

        val frames = (durationUs * FPS / 1_000_000L).toInt() + 1
        var frame = 0
        val info = MediaCodec.BufferInfo()
        var videoTrack = -1
        var started = false
        var outputDone = false
        try {
            while (!outputDone) {
                if (frame <= frames) {
                    val i = enc.dequeueInputBuffer(TIMEOUT)
                    if (i >= 0) {
                        val pts = frame.toLong() * 1_000_000L / FPS
                        if (frame == frames) {
                            enc.queueInputBuffer(i, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        } else {
                            val img = enc.getInputImage(i)!!
                            val cur = if (second != null && pts >= switchUs) second else first
                            fillPlane(img.planes[0], cur.y, w, h)
                            fillPlane(img.planes[1], cur.u, w / 2, h / 2)
                            fillPlane(img.planes[2], cur.v, w / 2, h / 2)
                            enc.queueInputBuffer(i, 0, w * h * 3 / 2, pts, 0)
                        }
                        frame++
                    }
                }
                val o = enc.dequeueOutputBuffer(info, TIMEOUT)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    videoTrack = muxer.addTrack(enc.outputFormat)
                    val audioTrack = muxer.addTrack(audioFormat)
                    muxer.start()
                    started = true
                    val ab = MediaCodec.BufferInfo()
                    for (s in audioSamples) {
                        ab.set(0, s.data.size, s.ptsUs, s.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM.inv())
                        muxer.writeSampleData(audioTrack, ByteBuffer.wrap(s.data), ab)
                    }
                } else if (o >= 0) {
                    if (started && info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                        val buf = enc.getOutputBuffer(o)!!
                        buf.position(info.offset)
                        buf.limit(info.offset + info.size)
                        muxer.writeSampleData(videoTrack, buf, info)
                    }
                    enc.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outputDone = true
                }
            }
        } finally {
            enc.stop(); enc.release()
        }
    }

    /**
     * Image -> plans Y, U, V. Dimensions multiples de 16 (exigées par les
     * encodeurs H.264) : on complète les bords avec la couleur du fond au lieu
     * de redimensionner, pour garder le texte net. Une seconde image prend les
     * dimensions de la première ([like]).
     */
    private fun toYuv(path: String, like: Yuv?): Yuv {
        val src = BitmapFactory.decodeFile(path) ?: throw IllegalStateException("Image illisible")
        val scaled = if (src.width > 1088) {
            Bitmap.createScaledBitmap(src, 1088, (src.height.toLong() * 1088 / src.width).toInt(), true)
        } else src
        val w = like?.w ?: ((scaled.width + 15) / 16 * 16)
        val h = like?.h ?: ((scaled.height + 15) / 16 * 16)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        Canvas(bmp).apply {
            drawColor(scaled.getPixel(0, 0))
            drawBitmap(scaled, ((w - scaled.width) / 2).toFloat(), ((h - scaled.height) / 2).toFloat(), null)
        }
        if (scaled != src) scaled.recycle()
        src.recycle()
        val argb = IntArray(w * h)
        bmp.getPixels(argb, 0, w, 0, 0, w, h)
        bmp.recycle()
        val yP = ByteArray(w * h)
        val uP = ByteArray(w * h / 4)
        val vP = ByteArray(w * h / 4)
        for (y in 0 until h) for (x in 0 until w) {
            val c = argb[y * w + x]
            val r = (c shr 16) and 0xff; val g = (c shr 8) and 0xff; val bl = c and 0xff
            yP[y * w + x] = (((66 * r + 129 * g + 25 * bl + 128) shr 8) + 16).coerceIn(0, 255).toByte()
            if (y % 2 == 0 && x % 2 == 0) {
                val k = (y / 2) * (w / 2) + x / 2
                uP[k] = (((-38 * r - 74 * g + 112 * bl + 128) shr 8) + 128).coerceIn(0, 255).toByte()
                vP[k] = (((112 * r - 94 * g - 18 * bl + 128) shr 8) + 128).coerceIn(0, 255).toByte()
            }
        }
        return Yuv(w, h, yP, uP, vP)
    }

    /** Copie un plan Y, U ou V dans l'image d'entrée de l'encodeur (pas et lignes variables). */
    private fun fillPlane(plane: android.media.Image.Plane, data: ByteArray, w: Int, h: Int) {
        val buf = plane.buffer
        val row = plane.rowStride
        val px = plane.pixelStride
        if (px == 1 && row == w) {
            buf.put(data, 0, w * h)
            return
        }
        for (y in 0 until h) {
            val base = y * row
            if (px == 1) {
                buf.position(base)
                buf.put(data, y * w, w)
            } else {
                for (x in 0 until w) buf.put(base + x * px, data[y * w + x])
            }
        }
    }
}
