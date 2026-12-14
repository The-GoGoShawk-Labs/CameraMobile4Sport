package com.goshawk.volleylive.stream

import android.content.Context
import android.graphics.Bitmap
import android.opengl.GLES20
import android.opengl.GLES30
import android.util.Log
import com.pedro.encoder.input.gl.render.filters.NoFilterRender
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Lightweight passthrough OpenGL filter attached as the last filter in RootEncoder's GL chain.
 *
 * - Passes the full-resolution (e.g. 1920x1080) stream with scoreboard overlay untouched to MediaCodec H.264.
 * - Periodically downscales the composited FBO on the GPU to a small offscreen FBO (e.g. 480x270 = 518 KB,
 *   16x smaller than 1080p) using ES 3.0 glBlitFramebuffer (with hardware Y-flip) and performs a non-blocking
 *   asynchronous DMA readback via double-buffered Pixel Buffer Objects (PBOs).
 * - Typical GL thread overhead: < 1-2 ms (vs 115-160 ms with full-res glInterface.takePhoto()).
 * - Compresses JPEG on Dispatchers.Default using a single reusable Bitmap + ByteArrayOutputStream to avoid
 *   GC pauses, with drop-if-busy backpressure so the encoder thread is never stalled.
 */
class LowResPreviewCaptureFilterRender(
    private val compressionScope: CoroutineScope,
    private val onJpegFrame: (ByteArray) -> Unit,
    private val onGlCaptureTimingUs: ((Long) -> Unit)? = null,
    private val onStatsWindow: ((Map<String, Any>) -> Unit)? = null
) : NoFilterRender() {

    companion object {
        private const val TAG = "LowResPreviewFilter"
        private const val DEFAULT_MAX_EDGE = 480
        private const val DEFAULT_QUALITY = 42
        private const val DEFAULT_TARGET_FPS = 10
    }

    @Volatile
    private var captureEnabled: Boolean = false

    @Volatile
    private var targetIntervalNs: Long = 1_000_000_000L / DEFAULT_TARGET_FPS

    @Volatile
    private var maxEdgePx: Int = DEFAULT_MAX_EDGE

    @Volatile
    private var jpegQuality: Int = DEFAULT_QUALITY

    private val compressionInFlight = AtomicBoolean(false)
    private val compressionLock = Any()

    // GL resources (touched ONLY on RootEncoder's GL thread)
    private var isEs3Supported: Boolean = false
    private var blitChecked: Boolean = false
    private var blitSupported: Boolean = true
    private var downscaleFboId: Int = 0
    private var downscaleTexId: Int = 0
    private val pboIds = IntArray(2)
    private var pboWriteIndex: Int = 0
    private var pboPrimed: Boolean = false
    private var allocatedTargetW: Int = 0
    private var allocatedTargetH: Int = 0
    private var lastCaptureNs: Long = 0L

    // Reusable CPU buffers (touched under compressionLock / handoff gated by compressionInFlight)
    private var pixelCopyBuffer: ByteBuffer? = null
    private var reusableBitmap: Bitmap? = null
    private var reusableBitmapW: Int = 0
    private var reusableBitmapH: Int = 0
    private val reusableJpegOut = ByteArrayOutputStream(32 * 1024)

    // Diagnostics window (5s)
    private var statsWindowStartMs: Long = 0L
    private var statsSent: Int = 0
    private var statsDroppedBusy: Int = 0
    private var statsSumGlUs: Long = 0L
    private var statsMaxGlUs: Long = 0L
    private var statsSumCompressMs: Long = 0L
    private var statsSumBytes: Long = 0L

    fun configure(
        enabled: Boolean,
        targetFps: Int = DEFAULT_TARGET_FPS,
        maxEdge: Int = DEFAULT_MAX_EDGE,
        quality: Int = DEFAULT_QUALITY
    ) {
        val clampedFps = targetFps.coerceIn(1, 15)
        targetIntervalNs = 1_000_000_000L / clampedFps
        maxEdgePx = maxEdge.coerceIn(240, 640)
        jpegQuality = quality.coerceIn(25, 80)
        captureEnabled = enabled
        if (!enabled) {
            pboPrimed = false
        }
    }

    fun updateEffectiveFps(effectiveFps: Int) {
        val clampedFps = effectiveFps.coerceIn(1, 15)
        targetIntervalNs = 1_000_000_000L / clampedFps
    }

    override fun initGlFilter(context: Context) {
        super.initGlFilter(context)
        val versionStr = try {
            GLES20.glGetString(GLES20.GL_VERSION) ?: ""
        } catch (_: Exception) {
            ""
        }
        isEs3Supported = versionStr.contains("OpenGL ES 3.")
        blitChecked = false
        blitSupported = isEs3Supported
        pboPrimed = false
        lastCaptureNs = 0L
        Log.i(TAG, "initGlFilter: glVersion='$versionStr', isEs3Supported=$isEs3Supported")
    }

    override fun drawFilter() {
        // 1. Always execute full-res passthrough first so the YouTube H.264 stream is untouched.
        super.drawFilter()

        if (!captureEnabled || !isEs3Supported || !blitSupported) return

        val srcW = width
        val srcH = height
        if (srcW <= 0 || srcH <= 0) return

        val nowNs = System.nanoTime()
        if (lastCaptureNs != 0L && (nowNs - lastCaptureNs) < targetIntervalNs) {
            return
        }
        lastCaptureNs = nowNs

        val srcFbo = renderHandler?.fboId?.firstOrNull() ?: 0
        if (srcFbo == 0) return

        val glStartNs = System.nanoTime()
        try {
            val (targetW, targetH) = computeTargetSize(srcW, srcH, maxEdgePx)
            ensureDownscaleTargets(targetW, targetH)
            if (downscaleFboId == 0 || pboIds[0] == 0 || pboIds[1] == 0) return

            val byteCount = targetW * targetH * 4

            // 2. Hardware GPU downscale + hardware Y-flip (dstY0=targetH -> dstY1=0)
            GLES30.glBindFramebuffer(GLES30.GL_READ_FRAMEBUFFER, srcFbo)
            GLES30.glBindFramebuffer(GLES30.GL_DRAW_FRAMEBUFFER, downscaleFboId)
            GLES30.glBlitFramebuffer(
                0, 0, srcW, srcH,
                0, targetH, targetW, 0,
                GLES30.GL_COLOR_BUFFER_BIT,
                GLES30.GL_LINEAR
            )

            if (!blitChecked) {
                blitChecked = true
                val err = GLES20.glGetError()
                if (err != GLES20.GL_NO_ERROR) {
                    Log.w(TAG, "glBlitFramebuffer with GL_LINEAR returned GL error 0x${Integer.toHexString(err)}; disabling PBO capture")
                    blitSupported = false
                    restoreGlState(srcFbo, srcW, srcH)
                    return
                }
            }

            // 3. Bind downscale FBO as read source for async PBO readback
            GLES30.glBindFramebuffer(GLES30.GL_READ_FRAMEBUFFER, downscaleFboId)
            GLES20.glPixelStorei(GLES20.GL_PACK_ALIGNMENT, 4)

            val writeIdx = pboWriteIndex
            val readIdx = 1 - writeIdx

            // 4. Kick off non-blocking DMA read of CURRENT frame into write PBO
            GLES30.glBindBuffer(GLES30.GL_PIXEL_PACK_BUFFER, pboIds[writeIdx])
            GLES30.glReadPixels(
                0, 0, targetW, targetH,
                GLES20.GL_RGBA,
                GLES20.GL_UNSIGNED_BYTE,
                0
            )

            // 5. Map PREVIOUS PBO (already transferred by GPU DMA -> near-zero stall)
            var dispatchedFrame = false
            if (pboPrimed) {
                if (compressionInFlight.compareAndSet(false, true)) {
                    GLES30.glBindBuffer(GLES30.GL_PIXEL_PACK_BUFFER, pboIds[readIdx])
                    val mapped = GLES30.glMapBufferRange(
                        GLES30.GL_PIXEL_PACK_BUFFER,
                        0,
                        byteCount,
                        GLES30.GL_MAP_READ_BIT
                    ) as? ByteBuffer

                    if (mapped != null) {
                        val copyBuf = ensurePixelCopyBuffer(byteCount)
                        copyBuf.clear()
                        mapped.rewind()
                        copyBuf.put(mapped)
                        copyBuf.rewind()
                        GLES30.glUnmapBuffer(GLES30.GL_PIXEL_PACK_BUFFER)
                        dispatchedFrame = true

                        val qualitySnapshot = jpegQuality
                        val glElapsedUs = (System.nanoTime() - glStartNs) / 1000L
                        onGlCaptureTimingUs?.invoke(glElapsedUs)
                        dispatchCompression(copyBuf, targetW, targetH, qualitySnapshot, glElapsedUs)
                    } else {
                        GLES30.glUnmapBuffer(GLES30.GL_PIXEL_PACK_BUFFER)
                        compressionInFlight.set(false)
                    }
                } else {
                    synchronized(compressionLock) {
                        statsDroppedBusy++
                    }
                }
            }

            GLES30.glBindBuffer(GLES30.GL_PIXEL_PACK_BUFFER, 0)
            pboWriteIndex = readIdx
            pboPrimed = true

            if (!dispatchedFrame) {
                val glElapsedUs = (System.nanoTime() - glStartNs) / 1000L
                onGlCaptureTimingUs?.invoke(glElapsedUs)
            }
        } catch (e: Exception) {
            Log.w(TAG, "drawFilter preview capture error: ${e.message}")
        } finally {
            // 6. Always restore RootEncoder's exact FBO and viewport state
            restoreGlState(srcFbo, srcW, srcH)
        }
    }

    private fun restoreGlState(srcFbo: Int, srcW: Int, srcH: Int) {
        try {
            GLES30.glBindBuffer(GLES30.GL_PIXEL_PACK_BUFFER, 0)
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, srcFbo)
            GLES20.glViewport(0, 0, srcW, srcH)
        } catch (_: Exception) {}
    }

    private fun computeTargetSize(srcW: Int, srcH: Int, maxEdge: Int): Pair<Int, Int> {
        val longer = maxOf(srcW, srcH)
        val scale = if (longer > maxEdge) maxEdge.toFloat() / longer.toFloat() else 1.0f
        val targetW = ((srcW * scale).toInt() and -2).coerceAtLeast(16)
        val targetH = ((srcH * scale).toInt() and -2).coerceAtLeast(16)
        return targetW to targetH
    }

    private fun ensureDownscaleTargets(targetW: Int, targetH: Int) {
        if (downscaleFboId != 0 && allocatedTargetW == targetW && allocatedTargetH == targetH) {
            return
        }
        releaseGlTargets()

        val fbos = IntArray(1)
        val texs = IntArray(1)
        GLES20.glGenFramebuffers(1, fbos, 0)
        GLES20.glGenTextures(1, texs, 0)
        downscaleFboId = fbos[0]
        downscaleTexId = texs[0]

        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, downscaleTexId)
        GLES20.glTexImage2D(
            GLES20.GL_TEXTURE_2D,
            0,
            GLES20.GL_RGBA,
            targetW,
            targetH,
            0,
            GLES20.GL_RGBA,
            GLES20.GL_UNSIGNED_BYTE,
            null
        )
        GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE)

        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, downscaleFboId)
        GLES20.glFramebufferTexture2D(
            GLES20.GL_FRAMEBUFFER,
            GLES20.GL_COLOR_ATTACHMENT0,
            GLES20.GL_TEXTURE_2D,
            downscaleTexId,
            0
        )

        val status = GLES20.glCheckFramebufferStatus(GLES20.GL_FRAMEBUFFER)
        if (status != GLES20.GL_FRAMEBUFFER_COMPLETE) {
            Log.w(TAG, "Downscale FBO incomplete: status=0x${Integer.toHexString(status)}")
            releaseGlTargets()
            return
        }

        val byteCount = targetW * targetH * 4
        GLES30.glGenBuffers(2, pboIds, 0)
        for (i in 0..1) {
            GLES30.glBindBuffer(GLES30.GL_PIXEL_PACK_BUFFER, pboIds[i])
            GLES30.glBufferData(
                GLES30.GL_PIXEL_PACK_BUFFER,
                byteCount,
                null,
                GLES30.GL_STREAM_READ
            )
        }
        GLES30.glBindBuffer(GLES30.GL_PIXEL_PACK_BUFFER, 0)
        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, 0)

        allocatedTargetW = targetW
        allocatedTargetH = targetH
        pboWriteIndex = 0
        pboPrimed = false
        Log.i(TAG, "Allocated GPU downscale FBO + double PBO: ${targetW}x${targetH} (${byteCount / 1024} KB/frame)")
    }

    private fun ensurePixelCopyBuffer(byteCount: Int): ByteBuffer {
        val existing = pixelCopyBuffer
        if (existing != null && existing.capacity() == byteCount) {
            return existing
        }
        val created = ByteBuffer.allocateDirect(byteCount)
        pixelCopyBuffer = created
        return created
    }

    private fun dispatchCompression(
        rgbaBuffer: ByteBuffer,
        width: Int,
        height: Int,
        quality: Int,
        glElapsedUs: Long
    ) {
        compressionScope.launch(Dispatchers.Default) {
            val compressStartMs = System.currentTimeMillis()
            try {
                val jpegBytes = synchronized(compressionLock) {
                    val bmp = ensureReusableBitmap(width, height)
                    rgbaBuffer.rewind()
                    bmp.copyPixelsFromBuffer(rgbaBuffer)
                    reusableJpegOut.reset()
                    bmp.compress(Bitmap.CompressFormat.JPEG, quality, reusableJpegOut)
                    reusableJpegOut.toByteArray()
                }
                val compressMs = System.currentTimeMillis() - compressStartMs
                if (jpegBytes.isNotEmpty()) {
                    onJpegFrame(jpegBytes)
                }
                recordStats(glElapsedUs, compressMs, jpegBytes.size, width, height)
            } catch (e: Exception) {
                Log.w(TAG, "Background JPEG compression failed: ${e.message}")
            } finally {
                compressionInFlight.set(false)
            }
        }
    }

    private fun ensureReusableBitmap(width: Int, height: Int): Bitmap {
        val existing = reusableBitmap
        if (existing != null && !existing.isRecycled && reusableBitmapW == width && reusableBitmapH == height) {
            return existing
        }
        existing?.recycle()
        val created = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        reusableBitmap = created
        reusableBitmapW = width
        reusableBitmapH = height
        return created
    }

    private fun recordStats(glUs: Long, compressMs: Long, bytes: Int, width: Int, height: Int) {
        val report: Map<String, Any>?
        synchronized(compressionLock) {
            val nowMs = System.currentTimeMillis()
            if (statsWindowStartMs == 0L) {
                statsWindowStartMs = nowMs
            }
            statsSent++
            statsSumGlUs += glUs
            if (glUs > statsMaxGlUs) statsMaxGlUs = glUs
            statsSumCompressMs += compressMs
            statsSumBytes += bytes

            val windowMs = nowMs - statsWindowStartMs
            if (windowMs >= 5_000L) {
                val fps = (statsSent * 1000.0) / windowMs.coerceAtLeast(1L)
                val avgGlUs = if (statsSent > 0) statsSumGlUs / statsSent else 0L
                val avgCompressMs = if (statsSent > 0) statsSumCompressMs / statsSent else 0L
                val avgBytes = if (statsSent > 0) statsSumBytes / statsSent else 0L
                report = mapOf(
                    "fps" to String.format(java.util.Locale.US, "%.1f", fps),
                    "sent" to statsSent,
                    "droppedBusy" to statsDroppedBusy,
                    "avgGlUs" to avgGlUs,
                    "maxGlUs" to statsMaxGlUs,
                    "avgCompressMs" to avgCompressMs,
                    "avgBytes" to avgBytes,
                    "res" to "${width}x${height}"
                )
                statsWindowStartMs = nowMs
                statsSent = 0
                statsDroppedBusy = 0
                statsSumGlUs = 0L
                statsMaxGlUs = 0L
                statsSumCompressMs = 0L
                statsSumBytes = 0L
            } else {
                report = null
            }
        }
        if (report != null) {
            onStatsWindow?.invoke(report)
        }
    }

    private fun releaseGlTargets() {
        try {
            if (downscaleFboId != 0) {
                GLES20.glDeleteFramebuffers(1, intArrayOf(downscaleFboId), 0)
                downscaleFboId = 0
            }
            if (downscaleTexId != 0) {
                GLES20.glDeleteTextures(1, intArrayOf(downscaleTexId), 0)
                downscaleTexId = 0
            }
            if (pboIds[0] != 0 || pboIds[1] != 0) {
                GLES30.glDeleteBuffers(2, pboIds, 0)
                pboIds[0] = 0
                pboIds[1] = 0
            }
        } catch (_: Exception) {}
        allocatedTargetW = 0
        allocatedTargetH = 0
        pboPrimed = false
    }

    override fun release() {
        releaseGlTargets()
        synchronized(compressionLock) {
            try {
                reusableBitmap?.recycle()
            } catch (_: Exception) {}
            reusableBitmap = null
            reusableBitmapW = 0
            reusableBitmapH = 0
            pixelCopyBuffer = null
        }
        super.release()
    }
}
