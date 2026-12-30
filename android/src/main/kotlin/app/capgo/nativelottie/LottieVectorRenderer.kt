package app.capgo.nativelottie

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin

internal data class InteractiveParticle(
    var posX: Double,
    var posY: Double,
    var velX: Double,
    var velY: Double,
    val size: Double,
    var angle: Double,
    val spin: Double,
    val color: Int,
    val kind: Int,
    var age: Double,
    val life: Double
)

internal data class InteractiveRing(
    val posX: Double,
    val posY: Double,
    var age: Double,
    val life: Double,
    val color: Int
)

internal class LottieVectorRenderer {
    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
    private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val path = Path()
    private val rectF = RectF()

    fun render(
        canvas: Canvas,
        width: Float,
        height: Float,
        preset: LottiePreset,
        document: LottieJsonDocument?,
        progress: Double,
        stackedAlpha: Boolean,
        particles: List<InteractiveParticle>,
        rings: List<InteractiveRing>
    ) {
        if (!stackedAlpha) {
            fillPaint.shader = LinearGradient(
                0f, 0f, width, height,
                Color.rgb(9, 14, 26), Color.rgb(17, 28, 52),
                Shader.TileMode.CLAMP
            )
            fillPaint.alpha = 255
            canvas.drawRect(0f, 0f, width, height, fillPaint)
            fillPaint.shader = null
        }

        if (document != null) {
            drawLottieDocument(canvas, document, width, height, progress)
        } else {
            when (preset) {
                LottiePreset.CONFETTI_BURST -> drawConfettiBurst(canvas, width, height, progress)
                LottiePreset.PULSE_LOADER -> drawPulseLoader(canvas, width, height, progress)
                LottiePreset.SUCCESS_CHECK -> drawSuccessCheck(canvas, width, height, progress)
                LottiePreset.ORBITAL_RINGS -> drawOrbitalRings(canvas, width, height, progress)
                LottiePreset.WAVEFORM_EQ -> drawWaveformEq(canvas, width, height, progress)
            }
        }

        drawInteractiveBursts(canvas, width, height, particles, rings)
    }

    private fun drawConfettiBurst(canvas: Canvas, width: Float, height: Float, progress: Double) {
        val cx = width * 0.5f
        val cy = height * 0.52f
        val scale = min(width, height)

        if (progress < 0.55) {
            val ringT = easeOutCubic(progress / 0.55)
            val alpha = ((1.0 - progress / 0.55) * 0.85 * 255.0).roundToInt().coerceIn(0, 255)
            strokePaint.color = Color.argb(alpha, 56, 189, 248)
            strokePaint.strokeWidth = max(2f, scale * 0.018f * (1f - ringT.toFloat() * 0.7f))
            canvas.drawCircle(cx, cy, scale * (0.06f + ringT.toFloat() * 0.36f), strokePaint)
        }

        val pop = easeOutBack(min(1.0, progress * 3.5)).toFloat()
        val fade = if (progress > 0.82) ((1.0 - progress) / 0.18).coerceIn(0.0, 1.0) else 1.0
        canvas.save()
        canvas.translate(cx, cy)
        canvas.scale(pop, pop)
        canvas.rotate((progress * 90.0).toFloat())
        fillPaint.shader = null
        fillPaint.color = Color.argb((fade * 255.0).roundToInt().coerceIn(0, 255), 251, 191, 36)
        traceStar(path, 0f, 0f, 5, scale * 0.11f, scale * 0.048f)
        canvas.drawPath(path, fillPaint)
        canvas.restore()

        for (idx in 0 until 44) {
            val seed = idx.toDouble()
            val delay = hash01(seed * 1.7) * 0.14
            val local = ((progress - delay) / (1.0 - delay)).coerceIn(0.0, 1.0)
            if (local <= 0.0) continue

            val angle = (seed / 44.0) * PI * 2.0 + (hash01(seed * 3.9) - 0.5) * 0.35
            val vel = (0.28 + hash01(seed * 5.3) * 0.38) * scale
            val drag = 1.0 - exp(-local * 2.8)
            val px = cx + (cos(angle) * vel * drag).toFloat()
            val py = cy + (sin(angle) * vel * drag + scale * 0.34 * local * local).toFloat()
            val alpha = if (local > 0.72) ((1.0 - local) / 0.28).coerceIn(0.0, 1.0) else 1.0
            val rotDeg = Math.toDegrees(angle + local * (4.0 + hash01(seed * 9.1) * 8.0)).toFloat()
            val flip = max(0.25, abs(cos(local * 11.0 + seed))).toFloat()
            val size = scale * (0.02 + hash01(seed * 6.7) * 0.022).toFloat()
            val baseColor = PALETTE[idx % PALETTE.size]

            canvas.save()
            canvas.translate(px, py)
            canvas.rotate(rotDeg)
            canvas.scale(1f, flip)
            fillPaint.color = withAlpha(baseColor, (alpha * 255.0).roundToInt())
            when (idx % 3) {
                0 -> {
                    rectF.set(-size * 0.9f, -size * 0.35f, size * 0.9f, size * 0.35f)
                    canvas.drawRoundRect(rectF, size * 0.25f, size * 0.25f, fillPaint)
                }
                1 -> canvas.drawCircle(0f, 0f, size * 0.48f, fillPaint)
                else -> {
                    path.reset()
                    path.moveTo(0f, -size * 0.7f)
                    path.lineTo(size * 0.65f, size * 0.55f)
                    path.lineTo(-size * 0.65f, size * 0.55f)
                    path.close()
                    canvas.drawPath(path, fillPaint)
                }
            }
            canvas.restore()
        }
    }

    private fun drawPulseLoader(canvas: Canvas, width: Float, height: Float, progress: Double) {
        val cx = width * 0.5f
        val cy = height * 0.5f
        val scale = min(width, height)
        val tau = PI * 2.0

        for (ring in 0 until 4) {
            val phase = (progress + ring * 0.25) % 1.0
            val eased = easeOutCubic(phase)
            val radius = scale * (0.08f + eased.toFloat() * 0.34f)
            val alpha = ((1.0 - phase).pow(1.5) * 0.9 * 255.0).roundToInt().coerceIn(0, 255)
            strokePaint.color = Color.argb(alpha, 56, 189, 248)
            strokePaint.strokeWidth = max(2f, scale * 0.016f * (1f - phase.toFloat() * 0.65f))
            canvas.drawCircle(cx, cy, radius, strokePaint)
        }

        canvas.save()
        canvas.translate(cx, cy)
        canvas.rotate((progress * 360.0).toFloat())
        strokePaint.color = Color.rgb(167, 139, 250)
        strokePaint.strokeCap = Paint.Cap.ROUND
        strokePaint.strokeWidth = max(3f, scale * 0.022f)
        val arcR = scale * 0.2f
        rectF.set(-arcR, -arcR, arcR, arcR)
        canvas.drawArc(rectF, 0f, 207f, false, strokePaint)
        canvas.restore()

        for (dot in 0 until 6) {
            val angle = progress * tau + (dot / 6.0) * tau
            val orbitR = scale * (0.26 + 0.025 * sin(progress * tau * 2.0 + dot)).toFloat()
            val dx = cx + (cos(angle) * orbitR).toFloat()
            val dy = cy + (sin(angle) * orbitR).toFloat()
            val dotR = scale * (0.014 + 0.006 * sin(progress * tau + dot * 1.1)).toFloat()
            fillPaint.shader = null
            fillPaint.color = if (dot % 2 == 0) PALETTE[0] else PALETTE[3]
            canvas.drawCircle(dx, dy, dotR, fillPaint)
        }

        val coreR = scale * (0.105 * (1.0 + 0.12 * sin(progress * tau))).toFloat()
        fillPaint.shader = RadialGradient(
            cx - coreR * 0.3f, cy - coreR * 0.3f, max(1f, coreR * 1.25f),
            intArrayOf(Color.WHITE, PALETTE[0], Color.rgb(99, 102, 241), Color.TRANSPARENT),
            floatArrayOf(0f, 0.35f, 0.75f, 1f),
            Shader.TileMode.CLAMP
        )
        canvas.drawCircle(cx, cy, coreR * 1.25f, fillPaint)
        fillPaint.shader = null
    }

    private fun drawSuccessCheck(canvas: Canvas, width: Float, height: Float, progress: Double) {
        val cx = width * 0.5f
        val cy = height * 0.5f
        val scale = min(width, height)
        val radius = scale * 0.27f

        val ringDraw = easeOutCubic((progress / 0.42).coerceIn(0.0, 1.0))
        val fillAlpha = easeOutCubic(((progress - 0.25) / 0.22).coerceIn(0.0, 1.0))
        val checkDraw = easeOutCubic(((progress - 0.36) / 0.30).coerceIn(0.0, 1.0))
        val bounce = if (progress > 0.6 && progress < 0.85) {
            (1.0 + 0.06 * sin(((progress - 0.6) / 0.25) * PI)).toFloat()
        } else {
            1f
        }

        canvas.save()
        canvas.translate(cx, cy)
        canvas.scale(bounce, bounce)

        if (fillAlpha > 0.0) {
            fillPaint.shader = null
            fillPaint.color = Color.argb((fillAlpha * 0.24 * 255).roundToInt(), 16, 185, 129)
            canvas.drawCircle(0f, 0f, radius * 1.22f, fillPaint)
            fillPaint.color = Color.argb((fillAlpha * 0.95 * 255).roundToInt(), 20, 181, 122)
            canvas.drawCircle(0f, 0f, radius * 0.92f, fillPaint)
        }

        strokePaint.color = Color.rgb(110, 231, 183)
        strokePaint.strokeWidth = max(4f, scale * 0.03f)
        strokePaint.strokeCap = Paint.Cap.ROUND
        rectF.set(-radius, -radius, radius, radius)
        canvas.drawArc(rectF, -90f, (ringDraw * 360.0).toFloat(), false, strokePaint)

        if (checkDraw > 0.0) {
            val p0x = -radius * 0.42f
            val p0y = radius * 0.03f
            val p1x = -radius * 0.10f
            val p1y = radius * 0.34f
            val p2x = radius * 0.45f
            val p2y = -radius * 0.28f

            path.reset()
            path.moveTo(p0x, p0y)
            val seg1 = (checkDraw / 0.42).coerceIn(0.0, 1.0).toFloat()
            path.lineTo(p0x + (p1x - p0x) * seg1, p0y + (p1y - p0y) * seg1)
            if (checkDraw > 0.42) {
                val seg2 = ((checkDraw - 0.42) / 0.58).coerceIn(0.0, 1.0).toFloat()
                path.lineTo(p1x + (p2x - p1x) * seg2, p1y + (p2y - p1y) * seg2)
            }
            strokePaint.color = Color.WHITE
            strokePaint.strokeWidth = max(5f, scale * 0.044f)
            strokePaint.strokeJoin = Paint.Join.ROUND
            canvas.drawPath(path, strokePaint)
        }

        if (progress > 0.52 && progress < 0.95) {
            val sparkT = ((progress - 0.52) / 0.43).coerceIn(0.0, 1.0)
            val sparkAlpha = (sin(sparkT * PI) * 255.0).roundToInt().coerceIn(0, 255)
            strokePaint.color = Color.argb(sparkAlpha, 167, 243, 208)
            strokePaint.strokeWidth = max(2f, scale * 0.015f)
            for (idx in 0 until 12) {
                val angle = (idx / 12.0) * PI * 2.0
                val innerR = radius * (1.10 + sparkT * 0.22).toFloat()
                val outerR = radius * (1.22 + sparkT * 0.35).toFloat()
                canvas.drawLine(
                    (cos(angle) * innerR).toFloat(),
                    (sin(angle) * innerR).toFloat(),
                    (cos(angle) * outerR).toFloat(),
                    (sin(angle) * outerR).toFloat(),
                    strokePaint
                )
            }
        }
        canvas.restore()
    }

    private fun drawOrbitalRings(canvas: Canvas, width: Float, height: Float, progress: Double) {
        val cx = width * 0.5f
        val cy = height * 0.5f
        val scale = min(width, height)
        val tau = PI * 2.0

        val coreR = scale * 0.10f
        fillPaint.shader = null
        fillPaint.color = Color.argb(218, 79, 70, 229)
        canvas.drawCircle(cx, cy, coreR, fillPaint)
        fillPaint.color = Color.argb(242, 56, 189, 248)
        canvas.drawCircle(cx, cy, coreR * 0.68f, fillPaint)
        fillPaint.color = Color.WHITE
        canvas.drawCircle(cx, cy, coreR * 0.32f, fillPaint)

        val specs = arrayOf(
            OrbitDef(scale * 0.36f, scale * 0.14f, -25.8f, PALETTE[0], 0.0, 1.0),
            OrbitDef(scale * 0.33f, scale * 0.15f, 35.5f, PALETTE[4], 2.1, -1.0),
            OrbitDef(scale * 0.28f, scale * 0.12f, 90.0f, PALETTE[1], 4.2, 2.0)
        )

        for (orbit in specs) {
            canvas.save()
            canvas.translate(cx, cy)
            canvas.rotate(orbit.tiltDeg + (sin(progress * tau) * 4.6).toFloat())
            strokePaint.color = withAlpha(orbit.color, 122)
            strokePaint.strokeWidth = max(2f, scale * 0.012f)
            rectF.set(-orbit.rx, -orbit.ry, orbit.rx, orbit.ry)
            canvas.drawOval(rectF, strokePaint)

            val headAng = progress * tau * orbit.speed + orbit.phase
            val dir = if (orbit.speed >= 0.0) 1.0 else -1.0
            for (step in 10 downTo 0) {
                val trailAng = headAng - step * 0.095 * dir
                val tx = (cos(trailAng) * orbit.rx).toFloat()
                val ty = (sin(trailAng) * orbit.ry).toFloat()
                val depth = (0.72 + 0.28 * sin(trailAng)).toFloat()
                val frac = 1f - step / 11f
                val dotR = scale * (if (step == 0) 0.026f else 0.018f * frac) * depth
                fillPaint.color = if (step == 0) Color.WHITE else withAlpha(orbit.color, (frac * 174).roundToInt())
                canvas.drawCircle(tx, ty, dotR, fillPaint)
            }
            canvas.restore()
        }
    }

    private fun drawWaveformEq(canvas: Canvas, width: Float, height: Float, progress: Double) {
        val barCount = 15
        val scale = min(width, height)
        val totalW = width * 0.74f
        val slotW = totalW / barCount
        val barW = slotW * 0.62f
        val startX = (width - totalW) * 0.5f + (slotW - barW) * 0.5f
        val centerY = height * 0.5f
        val maxBarH = height * 0.66f
        val tau = PI * 2.0

        fillPaint.shader = null
        for (idx in 0 until barCount) {
            val norm = idx.toDouble() / (barCount - 1)
            val envelope = sin(norm * PI)
            val wave1 = sin(progress * tau * 2.0 + idx * 0.55) * 0.5 + 0.5
            val wave2 = cos(progress * tau * 3.0 - idx * 0.85) * 0.5 + 0.5
            val amp = 0.14 + (0.28 + 0.72 * envelope) * (wave1 * 0.62 + wave2 * 0.38)
            val barH = max(barW, (amp * maxBarH).toFloat())
            val x = startX + idx * slotW
            val y = centerY - barH * 0.5f

            val r = ((0.22 + norm * 0.74) * 255).roundToInt().coerceIn(0, 255)
            val g = ((0.74 - norm * 0.29) * 255).roundToInt().coerceIn(0, 255)
            val b = ((0.97 - norm * 0.26) * 255).roundToInt().coerceIn(0, 255)
            fillPaint.color = Color.rgb(r, g, b)
            rectF.set(x, y, x + barW, y + barH)
            canvas.drawRoundRect(rectF, barW * 0.5f, barW * 0.5f, fillPaint)

            val peakOffset = barH * 0.5f + scale * (0.025 + wave1 * 0.025).toFloat()
            val capH = barW * 0.35f
            fillPaint.color = Color.argb(224, 248, 250, 252)
            rectF.set(x, centerY - peakOffset - capH, x + barW, centerY - peakOffset)
            canvas.drawRoundRect(rectF, barW * 0.2f, barW * 0.2f, fillPaint)
        }
    }

    private fun drawLottieDocument(
        canvas: Canvas,
        doc: LottieJsonDocument,
        width: Float,
        height: Float,
        progress: Double
    ) {
        val frame = doc.inPoint + progress * (doc.outPoint - doc.inPoint)
        val scale = min(width / doc.width.toFloat(), height / doc.height.toFloat())
        val offsetX = (width - doc.width.toFloat() * scale) * 0.5f
        val offsetY = (height - doc.height.toFloat() * scale) * 0.5f

        canvas.save()
        canvas.translate(offsetX, offsetY)
        canvas.scale(scale, scale)

        for (layer in doc.layers.asReversed()) {
            if (frame < layer.inPoint || frame > layer.outPoint) continue
            canvas.save()
            val layerAlpha = applyTransform(canvas, layer.transform, frame)
            drawShapeItems(canvas, layer.shapes, frame, layerAlpha)
            canvas.restore()
        }
        canvas.restore()
    }

    private fun applyTransform(canvas: Canvas, transform: LottieTransform, frame: Double): Double {
        val pos = transform.position.evaluateVector(frame, doubleArrayOf(0.0, 0.0))
        val anchor = transform.anchor.evaluateVector(frame, doubleArrayOf(0.0, 0.0))
        val scale = transform.scale.evaluateVector(frame, doubleArrayOf(100.0, 100.0))
        val rot = transform.rotation.evaluateScalar(frame, 0.0)
        val opacity = (transform.opacity.evaluateScalar(frame, 100.0) / 100.0).coerceIn(0.0, 1.0)

        canvas.translate(pos.getOrElse(0) { 0.0 }.toFloat(), pos.getOrElse(1) { 0.0 }.toFloat())
        if (rot != 0.0) canvas.rotate(rot.toFloat())
        canvas.scale(
            (scale.getOrElse(0) { 100.0 } / 100.0).toFloat(),
            (scale.getOrElse(1) { 100.0 } / 100.0).toFloat()
        )
        canvas.translate(-anchor.getOrElse(0) { 0.0 }.toFloat(), -anchor.getOrElse(1) { 0.0 }.toFloat())
        return opacity
    }

    private fun drawShapeItems(canvas: Canvas, items: List<LottieShapeItem>, frame: Double, inheritedAlpha: Double) {
        val geometries = ArrayList<LottieShapeItem>()
        val paints = ArrayList<LottieShapeItem>()
        var groupTransform: LottieTransform? = null

        for (item in items) {
            when (item) {
                is LottieShapeItem.Group -> {
                    canvas.save()
                    drawShapeItems(canvas, item.items, frame, inheritedAlpha)
                    canvas.restore()
                }
                is LottieShapeItem.Transform -> groupTransform = item.transform
                is LottieShapeItem.Fill, is LottieShapeItem.Stroke -> paints.add(item)
                else -> geometries.add(item)
            }
        }

        val combinedAlpha = if (groupTransform != null) {
            inheritedAlpha * applyTransform(canvas, groupTransform, frame)
        } else {
            inheritedAlpha
        }
        if (geometries.isEmpty() || paints.isEmpty()) return

        path.reset()
        for (geom in geometries) {
            traceGeometry(path, geom, frame)
        }

        for (paint in paints) {
            when (paint) {
                is LottieShapeItem.Fill -> {
                    val rgb = paint.color.evaluateVector(frame, doubleArrayOf(1.0, 1.0, 1.0))
                    val op = (paint.opacity.evaluateScalar(frame, 100.0) / 100.0).coerceIn(0.0, 1.0)
                    fillPaint.shader = null
                    fillPaint.color = rgbToColor(rgb, op * combinedAlpha)
                    canvas.drawPath(path, fillPaint)
                }
                is LottieShapeItem.Stroke -> {
                    val rgb = paint.color.evaluateVector(frame, doubleArrayOf(1.0, 1.0, 1.0))
                    val op = (paint.opacity.evaluateScalar(frame, 100.0) / 100.0).coerceIn(0.0, 1.0)
                    strokePaint.color = rgbToColor(rgb, op * combinedAlpha)
                    strokePaint.strokeWidth = max(0.5f, paint.width.evaluateScalar(frame, 2.0).toFloat())
                    strokePaint.strokeCap = when (paint.lineCap) {
                        2 -> Paint.Cap.ROUND
                        3 -> Paint.Cap.SQUARE
                        else -> Paint.Cap.BUTT
                    }
                    strokePaint.strokeJoin = when (paint.lineJoin) {
                        2 -> Paint.Join.ROUND
                        3 -> Paint.Join.BEVEL
                        else -> Paint.Join.MITER
                    }
                    canvas.drawPath(path, strokePaint)
                }
                else -> Unit
            }
        }
    }

    private fun traceGeometry(target: Path, item: LottieShapeItem, frame: Double) {
        when (item) {
            is LottieShapeItem.Ellipse -> {
                val pos = item.position.evaluateVector(frame, doubleArrayOf(0.0, 0.0))
                val size = item.size.evaluateVector(frame, doubleArrayOf(100.0, 100.0))
                val hw = abs(size.getOrElse(0) { 0.0 }.toFloat()) * 0.5f
                val hh = abs(size.getOrElse(1) { 0.0 }.toFloat()) * 0.5f
                val px = pos.getOrElse(0) { 0.0 }.toFloat()
                val py = pos.getOrElse(1) { 0.0 }.toFloat()
                rectF.set(px - hw, py - hh, px + hw, py + hh)
                target.addOval(rectF, Path.Direction.CW)
            }
            is LottieShapeItem.Rect -> {
                val pos = item.position.evaluateVector(frame, doubleArrayOf(0.0, 0.0))
                val size = item.size.evaluateVector(frame, doubleArrayOf(100.0, 100.0))
                val hw = abs(size.getOrElse(0) { 0.0 }.toFloat()) * 0.5f
                val hh = abs(size.getOrElse(1) { 0.0 }.toFloat()) * 0.5f
                val rad = min(max(0f, item.radius.evaluateScalar(frame, 0.0).toFloat()), min(hw, hh))
                val px = pos.getOrElse(0) { 0.0 }.toFloat()
                val py = pos.getOrElse(1) { 0.0 }.toFloat()
                rectF.set(px - hw, py - hh, px + hw, py + hh)
                target.addRoundRect(rectF, rad, rad, Path.Direction.CW)
            }
            is LottieShapeItem.Polystar -> {
                val pos = item.position.evaluateVector(frame, doubleArrayOf(0.0, 0.0))
                val pts = max(3, item.points.evaluateScalar(frame, 5.0).roundToInt())
                val outerR = item.outerRadius.evaluateScalar(frame, 60.0).toFloat()
                val innerR = if (item.isPolygon) outerR else item.innerRadius.evaluateScalar(frame, outerR * 0.48).toFloat()
                val rotRad = Math.toRadians(item.rotation.evaluateScalar(frame, 0.0))
                traceStar(target, pos.getOrElse(0) { 0.0 }.toFloat(), pos.getOrElse(1) { 0.0 }.toFloat(), pts, outerR, innerR, rotRad, reset = false)
            }
            is LottieShapeItem.PathShape -> traceBezierPath(target, item.bezier)
            else -> Unit
        }
    }

    private fun traceBezierPath(target: Path, bezier: LottieBezierPath) {
        val verts = bezier.vertices
        if (verts.size < 2) return
        target.moveTo(verts[0].x, verts[0].y)
        for (idx in 1 until verts.size) {
            val prev = verts[idx - 1]
            val curr = verts[idx]
            val outTan = bezier.outTangents.getOrNull(idx - 1) ?: LottieVec2(0f, 0f)
            val inTan = bezier.inTangents.getOrNull(idx) ?: LottieVec2(0f, 0f)
            target.cubicTo(
                prev.x + outTan.x, prev.y + outTan.y,
                curr.x + inTan.x, curr.y + inTan.y,
                curr.x, curr.y
            )
        }
        if (bezier.closed) {
            val last = verts.last()
            val first = verts.first()
            val outTan = bezier.outTangents.getOrNull(verts.size - 1) ?: LottieVec2(0f, 0f)
            val inTan = bezier.inTangents.firstOrNull() ?: LottieVec2(0f, 0f)
            target.cubicTo(
                last.x + outTan.x, last.y + outTan.y,
                first.x + inTan.x, first.y + inTan.y,
                first.x, first.y
            )
            target.close()
        }
    }

    private fun drawInteractiveBursts(
        canvas: Canvas,
        width: Float,
        height: Float,
        particles: List<InteractiveParticle>,
        rings: List<InteractiveRing>
    ) {
        val scale = min(width, height)
        for (ring in rings) {
            val norm = (ring.age / max(0.01, ring.life)).coerceIn(0.0, 1.0)
            val radius = scale * (0.03f + easeOutCubic(norm).toFloat() * 0.28f)
            strokePaint.color = withAlpha(ring.color, ((1.0 - norm) * 0.85 * 255).roundToInt())
            strokePaint.strokeWidth = max(2f, scale * 0.014f * (1f - norm.toFloat() * 0.6f))
            canvas.drawCircle((ring.posX * width).toFloat(), (ring.posY * height).toFloat(), radius, strokePaint)
        }

        fillPaint.shader = null
        for (p in particles) {
            val norm = (p.age / max(0.01, p.life)).coerceIn(0.0, 1.0)
            val size = p.size.toFloat()
            canvas.save()
            canvas.translate((p.posX * width).toFloat(), (p.posY * height).toFloat())
            canvas.rotate(Math.toDegrees(p.angle).toFloat())
            fillPaint.color = withAlpha(p.color, ((1.0 - norm) * 255).roundToInt())
            when (p.kind) {
                0 -> canvas.drawRect(-size * 0.8f, -size * 0.35f, size * 0.8f, size * 0.35f, fillPaint)
                1 -> canvas.drawCircle(0f, 0f, size * 0.45f, fillPaint)
                else -> {
                    path.reset()
                    path.moveTo(0f, -size * 0.65f)
                    path.lineTo(size * 0.6f, size * 0.55f)
                    path.lineTo(-size * 0.6f, size * 0.55f)
                    path.close()
                    canvas.drawPath(path, fillPaint)
                }
            }
            canvas.restore()
        }
    }

    private fun traceStar(
        target: Path,
        cx: Float,
        cy: Float,
        points: Int,
        outerR: Float,
        innerR: Float,
        rotationRad: Double = 0.0,
        reset: Boolean = true
    ) {
        if (reset) target.reset()
        val total = max(3, points) * 2
        for (idx in 0 until total) {
            val r = if (idx % 2 == 0) outerR else innerR
            val angle = rotationRad - PI * 0.5 + (idx.toDouble() / total) * PI * 2.0
            val px = cx + (cos(angle) * r).toFloat()
            val py = cy + (sin(angle) * r).toFloat()
            if (idx == 0) target.moveTo(px, py) else target.lineTo(px, py)
        }
        target.close()
    }

    private fun rgbToColor(rgb: DoubleArray, alpha: Double): Int {
        val a = (alpha.coerceIn(0.0, 1.0) * 255.0).roundToInt()
        val r = (rgb.getOrElse(0) { 1.0 }.coerceIn(0.0, 1.0) * 255.0).roundToInt()
        val g = (rgb.getOrElse(1) { 1.0 }.coerceIn(0.0, 1.0) * 255.0).roundToInt()
        val b = (rgb.getOrElse(2) { 1.0 }.coerceIn(0.0, 1.0) * 255.0).roundToInt()
        return Color.argb(a, r, g, b)
    }

    private fun withAlpha(color: Int, alpha: Int): Int {
        return (alpha.coerceIn(0, 255) shl 24) or (color and 0x00FFFFFF)
    }

    private class OrbitDef(
        val rx: Float,
        val ry: Float,
        val tiltDeg: Float,
        val color: Int,
        val phase: Double,
        val speed: Double
    )

    companion object {
        val PALETTE = intArrayOf(
            0xFF38BDF8.toInt(),
            0xFFF472B6.toInt(),
            0xFFFBBF24.toInt(),
            0xFF34D399.toInt(),
            0xFFA78BFA.toInt(),
            0xFFFB7185.toInt(),
            0xFF60A5FA.toInt()
        )

        fun easeOutCubic(value: Double): Double {
            val inv = 1.0 - value.coerceIn(0.0, 1.0)
            return 1.0 - inv * inv * inv
        }

        fun easeOutBack(value: Double): Double {
            val clamped = value.coerceIn(0.0, 1.0)
            val coeff = 1.70158
            val shifted = clamped - 1.0
            return 1.0 + (coeff + 1.0) * shifted * shifted * shifted + coeff * shifted * shifted
        }

        fun hash01(seed: Double): Double {
            val raw = sin(seed * 12.9898 + 78.233) * 43758.5453
            return raw - floor(raw)
        }
    }
}
