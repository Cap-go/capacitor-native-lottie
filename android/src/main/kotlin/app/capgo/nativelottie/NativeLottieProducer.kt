package app.capgo.nativelottie

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.Rect
import android.os.Build
import android.view.Surface
import app.capgo.nativesurface.core.NativeSurfaceConfig
import app.capgo.nativesurface.core.NativeSurfaceProducer
import app.capgo.nativesurface.core.SurfaceInputEvent
import app.capgo.nativesurface.core.SurfaceWire
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin

/**
 * Hardware-accelerated Android `NativeSurfaceProducer` (`native-lottie`) rendering
 * 5 built-in procedural vector presets + lightweight Lottie JSON keyframe layers
 * with full stacked RGB+Alpha transparency onto the MediaCodec input Surface.
 */
class NativeLottieProducer : NativeSurfaceProducer {
    override val producerType: String = "native-lottie"

    private val stateLock = Any()
    private val running = AtomicBoolean(false)
    private var renderThread: Thread? = null

    private var preset: LottiePreset = LottiePreset.CONFETTI_BURST
    private var document: LottieJsonDocument? = null
    private var loop: Boolean = true
    private var speed: Double = 1.0
    private var isPlaying: Boolean = true
    private var progress: Double = 0.0
    private var burstSeed: Int = 0

    private var isScrubbing: Boolean = false
    private var dragStartX: Double = 0.5
    private var dragStartProgress: Double = 0.0
    private val particles = ArrayList<InteractiveParticle>()
    private val rings = ArrayList<InteractiveRing>()

    private val alphaPaint: Paint by lazy {
        Paint().apply {
            colorFilter = ColorMatrixColorFilter(
                ColorMatrix(
                    floatArrayOf(
                        0f, 0f, 0f, 1f, 0f,
                        0f, 0f, 0f, 1f, 0f,
                        0f, 0f, 0f, 1f, 0f,
                        0f, 0f, 0f, 0f, 255f
                    )
                )
            )
        }
    }

    override fun start(config: NativeSurfaceConfig, inputSurface: Surface, onFrameSubmitted: () -> Unit) {
        stop()
        synchronized(stateLock) {
            applyLoadPayloadLocked(config.options)
        }
        running.set(true)
        val frameIntervalNs = 1_000_000_000L / config.fps.coerceIn(1, 120)

        renderThread = Thread({
            val renderer = LottieVectorRenderer()
            val width = config.alignedWidth
            val height = config.alignedHeight
            var offscreenBitmap: Bitmap? = null
            var offscreenCanvas: Canvas? = null
            if (config.stackedAlpha) {
                offscreenBitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                offscreenCanvas = Canvas(offscreenBitmap)
            }

            var lastNs = System.nanoTime()
            var deadline = lastNs

            try {
                while (running.get() && inputSurface.isValid) {
                    val remaining = deadline - System.nanoTime()
                    if (remaining > 0L) {
                        try {
                            Thread.sleep(remaining / 1_000_000L, (remaining % 1_000_000L).toInt())
                        } catch (_: InterruptedException) {
                            break
                        }
                    }
                    if (!running.get()) break

                    val nowNs = System.nanoTime()
                    val deltaSec = ((nowNs - lastNs) / 1_000_000_000.0).coerceIn(0.0, 0.1)
                    lastNs = nowNs
                    deadline += frameIntervalNs
                    if (deadline <= nowNs) deadline = nowNs + frameIntervalNs

                    val snapshot = synchronized(stateLock) {
                        advanceLocked(deltaSec)
                        SceneSnapshot(
                            preset = preset,
                            document = document,
                            progress = progress,
                            particles = particles.map { it.copy() },
                            rings = rings.map { it.copy() }
                        )
                    }

                    val surfaceCanvas = try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            inputSurface.lockHardwareCanvas()
                        } else {
                            inputSurface.lockCanvas(null)
                        }
                    } catch (_: Throwable) {
                        break
                    }

                    try {
                        if (config.stackedAlpha && offscreenBitmap != null && offscreenCanvas != null) {
                            offscreenCanvas.drawColor(Color.TRANSPARENT, PorterDuff.Mode.CLEAR)
                            renderer.render(
                                canvas = offscreenCanvas,
                                width = width.toFloat(),
                                height = height.toFloat(),
                                preset = snapshot.preset,
                                document = snapshot.document,
                                progress = snapshot.progress,
                                stackedAlpha = true,
                                particles = snapshot.particles,
                                rings = snapshot.rings
                            )
                            surfaceCanvas.drawColor(Color.BLACK)
                            surfaceCanvas.drawBitmap(offscreenBitmap, 0f, 0f, null)
                            val src = Rect(0, 0, width, height)
                            val dst = Rect(0, height, width, height * 2)
                            surfaceCanvas.drawBitmap(offscreenBitmap, src, dst, alphaPaint)
                        } else {
                            renderer.render(
                                canvas = surfaceCanvas,
                                width = width.toFloat(),
                                height = height.toFloat(),
                                preset = snapshot.preset,
                                document = snapshot.document,
                                progress = snapshot.progress,
                                stackedAlpha = false,
                                particles = snapshot.particles,
                                rings = snapshot.rings
                            )
                        }
                    } finally {
                        try {
                            inputSurface.unlockCanvasAndPost(surfaceCanvas)
                            onFrameSubmitted()
                        } catch (_: Throwable) {
                            // Surface released during teardown
                        }
                    }
                }
            } finally {
                offscreenBitmap?.recycle()
            }
        }, "CapgoNativeLottie-Render").apply {
            isDaemon = true
            start()
        }
    }

    override fun stop() {
        running.set(false)
        try {
            renderThread?.interrupt()
            renderThread?.join(400)
        } catch (_: Throwable) {
        }
        renderThread = null
        synchronized(stateLock) {
            particles.clear()
            rings.clear()
        }
    }

    override fun handleInput(event: SurfaceInputEvent) {
        synchronized(stateLock) {
            when (event.type) {
                SurfaceWire.INPUT_POINTER_DOWN -> {
                    val nx = event.x.toDouble().coerceIn(0.0, 1.0)
                    val ny = event.y.toDouble().coerceIn(0.0, 1.0)
                    isScrubbing = true
                    dragStartX = nx
                    dragStartProgress = progress
                    spawnBurstLocked(nx, ny)
                }
                SurfaceWire.INPUT_POINTER_MOVE -> {
                    if (!isScrubbing) return
                    val nx = event.x.toDouble().coerceIn(0.0, 1.0)
                    val delta = nx - dragStartX
                    if (abs(delta) > 0.015) {
                        var wrapped = (dragStartProgress + delta) % 1.0
                        if (wrapped < 0.0) wrapped += 1.0
                        progress = wrapped
                    }
                }
                SurfaceWire.INPUT_POINTER_UP, SurfaceWire.INPUT_POINTER_CANCEL -> {
                    isScrubbing = false
                }
            }
        }
    }

    override fun handleCommand(command: String, payload: Map<String, String>): Map<String, Any>? {
        return synchronized(stateLock) {
            when (command) {
                "loadAnimation" -> {
                    applyLoadPayloadLocked(payload)
                    mapOf(
                        "ok" to true,
                        "preset" to preset.id,
                        "hasJson" to (document != null)
                    )
                }
                "play" -> {
                    if (!loop && progress >= 0.999 && speed > 0.0) {
                        progress = 0.0
                    } else if (!loop && progress <= 0.001 && speed < 0.0) {
                        progress = 1.0
                    }
                    isPlaying = true
                    mapOf("ok" to true, "playing" to true)
                }
                "pause" -> {
                    isPlaying = false
                    mapOf("ok" to true, "playing" to false)
                }
                "seek" -> {
                    val raw = payload["progress"]?.toDoubleOrNull() ?: 0.0
                    progress = raw.coerceIn(0.0, 1.0)
                    mapOf("ok" to true, "progress" to progress)
                }
                "setSpeed" -> {
                    val raw = payload["speed"]?.toDoubleOrNull() ?: 1.0
                    speed = raw.coerceIn(-8.0, 8.0)
                    mapOf("ok" to true, "speed" to speed)
                }
                "burst" -> {
                    val x = (payload["x"]?.toDoubleOrNull() ?: 0.5).coerceIn(0.0, 1.0)
                    val y = (payload["y"]?.toDoubleOrNull() ?: 0.5).coerceIn(0.0, 1.0)
                    spawnBurstLocked(x, y)
                    mapOf("ok" to true)
                }
                else -> null
            }
        }
    }

    private fun applyLoadPayloadLocked(payload: Map<String, String>) {
        payload["preset"]?.let { preset = LottiePreset.resolve(it) }
        if (payload.containsKey("animationJson")) {
            val raw = payload["animationJson"]?.trim().orEmpty()
            document = if (raw.isEmpty()) null else LottieJsonDocument.parse(raw)
        } else if (payload.containsKey("preset")) {
            document = null
        }
        payload["loop"]?.let { loop = it != "false" && it != "0" }
        payload["speed"]?.toDoubleOrNull()?.let { speed = it.coerceIn(-8.0, 8.0) }
        payload["autoplay"]?.let { isPlaying = it != "false" && it != "0" }
        progress = 0.0
    }

    private fun advanceLocked(deltaSec: Double) {
        if (isPlaying && !isScrubbing) {
            val duration = document?.durationSeconds ?: preset.durationSeconds
            var next = progress + (deltaSec * speed) / max(0.25, duration)
            if (loop) {
                next %= 1.0
                if (next < 0.0) next += 1.0
            } else if (next >= 1.0) {
                next = 1.0
                isPlaying = false
            } else if (next <= 0.0) {
                next = 0.0
                isPlaying = false
            }
            progress = next
        }

        val pIter = particles.iterator()
        while (pIter.hasNext()) {
            val item = pIter.next()
            item.age += deltaSec
            if (item.age >= item.life) {
                pIter.remove()
            } else {
                item.velY += 0.65 * deltaSec
                item.velX *= (1.0 - 0.8 * deltaSec)
                item.posX += item.velX * deltaSec
                item.posY += item.velY * deltaSec
                item.angle += item.spin * deltaSec
            }
        }

        val rIter = rings.iterator()
        while (rIter.hasNext()) {
            val ring = rIter.next()
            ring.age += deltaSec
            if (ring.age >= ring.life) {
                rIter.remove()
            }
        }
    }

    private fun spawnBurstLocked(posX: Double, posY: Double) {
        burstSeed += 1
        val palette = LottieVectorRenderer.PALETTE
        rings.add(InteractiveRing(posX, posY, 0.0, 0.75, palette[burstSeed % palette.size]))
        for (idx in 0 until 22) {
            val seed = (idx + burstSeed * 29).toDouble()
            val angle = (idx / 22.0) * PI * 2.0 + (LottieVectorRenderer.hash01(seed) - 0.5) * 0.25
            val vel = 0.22 + LottieVectorRenderer.hash01(seed * 3.1) * 0.48
            particles.add(
                InteractiveParticle(
                    posX = posX,
                    posY = posY,
                    velX = cos(angle) * vel,
                    velY = sin(angle) * vel - 0.12,
                    size = 5.0 + LottieVectorRenderer.hash01(seed * 7.3) * 8.0,
                    angle = LottieVectorRenderer.hash01(seed * 5.7) * PI * 2.0,
                    spin = (LottieVectorRenderer.hash01(seed * 11.1) - 0.5) * 14.0,
                    color = palette[(idx + burstSeed) % palette.size],
                    kind = idx % 3,
                    age = 0.0,
                    life = 0.7 + LottieVectorRenderer.hash01(seed * 2.3) * 0.55
                )
            )
        }
        while (particles.size > 160) {
            particles.removeAt(0)
        }
    }

    private data class SceneSnapshot(
        val preset: LottiePreset,
        val document: LottieJsonDocument?,
        val progress: Double,
        val particles: List<InteractiveParticle>,
        val rings: List<InteractiveRing>
    )
}
