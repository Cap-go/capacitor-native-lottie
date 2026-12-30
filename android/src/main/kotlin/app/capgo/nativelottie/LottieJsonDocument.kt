package app.capgo.nativelottie

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

data class LottieVec2(val x: Float, val y: Float)

data class LottieKeyframe(
    val time: Double,
    val startValues: DoubleArray,
    val endValues: DoubleArray?,
    val outX: Double,
    val outY: Double,
    val inX: Double,
    val inY: Double,
    val hold: Boolean
)

sealed class LottieProperty {
    data class Static(val values: DoubleArray) : LottieProperty()
    data class Keyframed(val frames: List<LottieKeyframe>) : LottieProperty()

    fun evaluateVector(frame: Double, fallback: DoubleArray): DoubleArray {
        return when (this) {
            is Static -> if (values.isEmpty()) fallback else values
            is Keyframed -> interpolate(frames, frame, fallback)
        }
    }

    fun evaluateScalar(frame: Double, fallback: Double): Double {
        val vec = evaluateVector(frame, doubleArrayOf(fallback))
        return if (vec.isNotEmpty()) vec[0] else fallback
    }

    companion object {
        private fun interpolate(frames: List<LottieKeyframe>, frame: Double, fallback: DoubleArray): DoubleArray {
            if (frames.isEmpty()) return fallback
            val first = frames.first()
            val last = frames.last()
            if (frame <= first.time) return if (first.startValues.isEmpty()) fallback else first.startValues
            if (frame >= last.time) {
                return when {
                    last.startValues.isNotEmpty() -> last.startValues
                    last.endValues != null && last.endValues.isNotEmpty() -> last.endValues
                    else -> fallback
                }
            }
            for (idx in 0 until frames.size - 1) {
                val cur = frames[idx]
                val next = frames[idx + 1]
                if (frame >= cur.time && frame <= next.time) {
                    val startVec = if (cur.startValues.isEmpty()) fallback else cur.startValues
                    if (cur.hold) return startVec
                    val endVec = cur.endValues ?: if (next.startValues.isEmpty()) startVec else next.startValues
                    val span = max(1e-5, next.time - cur.time)
                    val linear = ((frame - cur.time) / span).coerceIn(0.0, 1.0)
                    val eased = sampleCubic(linear, cur.outX, cur.outY, cur.inX, cur.inY)
                    val len = max(startVec.size, endVec.size)
                    return DoubleArray(len) { comp ->
                        val startVal = if (comp < startVec.size) startVec[comp] else 0.0
                        val endVal = if (comp < endVec.size) endVec[comp] else startVal
                        startVal + (endVal - startVal) * eased
                    }
                }
            }
            return if (last.startValues.isEmpty()) fallback else last.startValues
        }

        private fun sampleCubic(progress: Double, outX: Double, outY: Double, inX: Double, inY: Double): Double {
            if (progress <= 0.0) return 0.0
            if (progress >= 1.0) return 1.0
            var param = progress
            repeat(5) {
                val inv = 1.0 - param
                val sampleX = 3.0 * inv * inv * param * outX + 3.0 * inv * param * param * inX + param * param * param
                val slope = 3.0 * inv * inv * outX + 6.0 * inv * param * (inX - outX) + 3.0 * param * param * (1.0 - inX)
                if (abs(slope) < 1e-5) return@repeat
                param = (param - (sampleX - progress) / slope).coerceIn(0.0, 1.0)
            }
            val inv = 1.0 - param
            return 3.0 * inv * inv * param * outY + 3.0 * inv * param * param * inY + param * param * param
        }
    }
}

data class LottieTransform(
    val anchor: LottieProperty,
    val position: LottieProperty,
    val scale: LottieProperty,
    val rotation: LottieProperty,
    val opacity: LottieProperty
)

data class LottieBezierPath(
    val vertices: List<LottieVec2>,
    val inTangents: List<LottieVec2>,
    val outTangents: List<LottieVec2>,
    val closed: Boolean
)

sealed class LottieShapeItem {
    data class Group(val items: List<LottieShapeItem>) : LottieShapeItem()
    data class Transform(val transform: LottieTransform) : LottieShapeItem()
    data class Ellipse(val position: LottieProperty, val size: LottieProperty) : LottieShapeItem()
    data class Rect(val position: LottieProperty, val size: LottieProperty, val radius: LottieProperty) : LottieShapeItem()
    data class Polystar(
        val position: LottieProperty,
        val points: LottieProperty,
        val outerRadius: LottieProperty,
        val innerRadius: LottieProperty,
        val rotation: LottieProperty,
        val isPolygon: Boolean
    ) : LottieShapeItem()
    data class PathShape(val bezier: LottieBezierPath) : LottieShapeItem()
    data class Fill(val color: LottieProperty, val opacity: LottieProperty) : LottieShapeItem()
    data class Stroke(
        val color: LottieProperty,
        val opacity: LottieProperty,
        val width: LottieProperty,
        val lineCap: Int,
        val lineJoin: Int
    ) : LottieShapeItem()
}

data class LottieLayer(
    val inPoint: Double,
    val outPoint: Double,
    val transform: LottieTransform,
    val shapes: List<LottieShapeItem>
)

data class LottieJsonDocument(
    val width: Double,
    val height: Double,
    val frameRate: Double,
    val inPoint: Double,
    val outPoint: Double,
    val layers: List<LottieLayer>
) {
    val durationSeconds: Double
        get() = max(0.25, (outPoint - inPoint) / max(1.0, frameRate))

    companion object {
        @Suppress("UNCHECKED_CAST")
        fun parse(rawJson: String): LottieJsonDocument? {
            val trimmed = rawJson.trim()
            if (trimmed.isEmpty()) return null
            val root = try {
                MiniJsonParser(trimmed).parseValue() as? Map<String, Any?>
            } catch (_: Throwable) {
                null
            } ?: return null

            val width = max(1.0, readDouble(root["w"], 512.0))
            val height = max(1.0, readDouble(root["h"], 512.0))
            val frameRate = max(1.0, readDouble(root["fr"], 60.0))
            val inPoint = readDouble(root["ip"], 0.0)
            val rawOut = readDouble(root["op"], inPoint + frameRate * 2.0)
            val outPoint = if (rawOut > inPoint) rawOut else inPoint + frameRate * 2.0

            val rawLayers = root["layers"] as? List<Any?> ?: emptyList()
            val layers = rawLayers.mapNotNull { entry ->
                val map = entry as? Map<String, Any?> ?: return@mapNotNull null
                parseLayer(map, inPoint, outPoint)
            }
            return LottieJsonDocument(width, height, frameRate, inPoint, outPoint, layers)
        }

        @Suppress("UNCHECKED_CAST")
        private fun parseLayer(map: Map<String, Any?>, defaultIn: Double, defaultOut: Double): LottieLayer? {
            if (map["hd"] == true) return null
            if (readInt(map["ty"], -1) != 4) return null
            val rawShapes = map["shapes"] as? List<Any?> ?: return null
            val shapes = rawShapes.mapNotNull { item ->
                (item as? Map<String, Any?>)?.let { parseShapeItem(it) }
            }
            if (shapes.isEmpty()) return null
            return LottieLayer(
                inPoint = readDouble(map["ip"], defaultIn),
                outPoint = readDouble(map["op"], defaultOut),
                transform = parseTransform(map["ks"] as? Map<String, Any?>),
                shapes = shapes
            )
        }

        private fun parseTransform(map: Map<String, Any?>?): LottieTransform {
            return LottieTransform(
                anchor = parseProperty(map?.get("a"), doubleArrayOf(0.0, 0.0)),
                position = parseProperty(map?.get("p"), doubleArrayOf(0.0, 0.0)),
                scale = parseProperty(map?.get("s"), doubleArrayOf(100.0, 100.0)),
                rotation = parseProperty(map?.get("r"), doubleArrayOf(0.0)),
                opacity = parseProperty(map?.get("o"), doubleArrayOf(100.0))
            )
        }

        @Suppress("UNCHECKED_CAST")
        private fun parseShapeItem(map: Map<String, Any?>): LottieShapeItem? {
            return when (map["ty"] as? String) {
                "gr" -> {
                    val children = (map["it"] as? List<Any?> ?: emptyList()).mapNotNull { child ->
                        (child as? Map<String, Any?>)?.let { parseShapeItem(it) }
                    }
                    LottieShapeItem.Group(children)
                }
                "tr" -> LottieShapeItem.Transform(parseTransform(map))
                "el" -> LottieShapeItem.Ellipse(
                    position = parseProperty(map["p"], doubleArrayOf(0.0, 0.0)),
                    size = parseProperty(map["s"], doubleArrayOf(100.0, 100.0))
                )
                "rc" -> LottieShapeItem.Rect(
                    position = parseProperty(map["p"], doubleArrayOf(0.0, 0.0)),
                    size = parseProperty(map["s"], doubleArrayOf(100.0, 100.0)),
                    radius = parseProperty(map["r"], doubleArrayOf(0.0))
                )
                "sr" -> LottieShapeItem.Polystar(
                    position = parseProperty(map["p"], doubleArrayOf(0.0, 0.0)),
                    points = parseProperty(map["pt"], doubleArrayOf(5.0)),
                    outerRadius = parseProperty(map["or"], doubleArrayOf(60.0)),
                    innerRadius = parseProperty(map["ir"], doubleArrayOf(28.0)),
                    rotation = parseProperty(map["r"], doubleArrayOf(0.0)),
                    isPolygon = readInt(map["sy"], 1) == 2
                )
                "sh" -> parseBezierPath(map["ks"] as? Map<String, Any?>)?.let { LottieShapeItem.PathShape(it) }
                "fl" -> LottieShapeItem.Fill(
                    color = parseProperty(map["c"], doubleArrayOf(1.0, 1.0, 1.0)),
                    opacity = parseProperty(map["o"], doubleArrayOf(100.0))
                )
                "st" -> LottieShapeItem.Stroke(
                    color = parseProperty(map["c"], doubleArrayOf(1.0, 1.0, 1.0)),
                    opacity = parseProperty(map["o"], doubleArrayOf(100.0)),
                    width = parseProperty(map["w"], doubleArrayOf(2.0)),
                    lineCap = readInt(map["lc"], 1),
                    lineJoin = readInt(map["lj"], 1)
                )
                else -> null
            }
        }

        @Suppress("UNCHECKED_CAST")
        private fun parseBezierPath(ksMap: Map<String, Any?>?): LottieBezierPath? {
            val rawK = ksMap?.get("k") ?: return null
            val shapeMap = when (rawK) {
                is Map<*, *> -> rawK as? Map<String, Any?>
                is List<*> -> {
                    val firstFrame = rawK.firstOrNull() as? Map<String, Any?>
                    val startList = firstFrame?.get("s") as? List<*>
                    startList?.firstOrNull() as? Map<String, Any?>
                }
                else -> null
            } ?: return null

            val verts = readPoints(shapeMap["v"])
            if (verts.size < 2) return null
            return LottieBezierPath(
                vertices = verts,
                inTangents = readPoints(shapeMap["i"]),
                outTangents = readPoints(shapeMap["o"]),
                closed = shapeMap["c"] == true
            )
        }

        @Suppress("UNCHECKED_CAST")
        private fun parseProperty(raw: Any?, fallback: DoubleArray): LottieProperty {
            val map = raw as? Map<String, Any?> ?: return LottieProperty.Static(fallback)
            val rawK = map["k"] ?: return LottieProperty.Static(fallback)
            if (rawK is Number) {
                return LottieProperty.Static(doubleArrayOf(rawK.toDouble()))
            }
            if (rawK is List<*>) {
                val nums = readDoubleArray(rawK)
                if (nums != null && nums.isNotEmpty()) {
                    return LottieProperty.Static(nums)
                }
                val frames = rawK.mapNotNull { entry ->
                    (entry as? Map<String, Any?>)?.let { parseKeyframe(it) }
                }
                if (frames.isNotEmpty()) {
                    return LottieProperty.Keyframed(frames)
                }
            }
            return LottieProperty.Static(fallback)
        }

        @Suppress("UNCHECKED_CAST")
        private fun parseKeyframe(map: Map<String, Any?>): LottieKeyframe {
            val outMap = map["o"] as? Map<String, Any?>
            val inMap = map["i"] as? Map<String, Any?>
            return LottieKeyframe(
                time = readDouble(map["t"], 0.0),
                startValues = readDoubleArray(map["s"]) ?: doubleArrayOf(),
                endValues = readDoubleArray(map["e"]),
                outX = readAxis(outMap?.get("x"), 0.33),
                outY = readAxis(outMap?.get("y"), 0.33),
                inX = readAxis(inMap?.get("x"), 0.67),
                inY = readAxis(inMap?.get("y"), 0.67),
                hold = readInt(map["h"], 0) == 1
            )
        }

        private fun readAxis(raw: Any?, fallback: Double): Double {
            if (raw is Number) return raw.toDouble()
            val arr = readDoubleArray(raw)
            if (arr != null && arr.isNotEmpty()) return arr[0]
            return fallback
        }

        private fun readPoints(raw: Any?): List<LottieVec2> {
            val list = raw as? List<*> ?: return emptyList()
            return list.mapNotNull { entry ->
                val pair = entry as? List<*> ?: return@mapNotNull null
                if (pair.size < 2) return@mapNotNull null
                val x = (pair[0] as? Number)?.toFloat() ?: return@mapNotNull null
                val y = (pair[1] as? Number)?.toFloat() ?: return@mapNotNull null
                LottieVec2(x, y)
            }
        }

        private fun readDoubleArray(raw: Any?): DoubleArray? {
            val list = raw as? List<*> ?: return null
            val out = DoubleArray(list.size)
            for (idx in list.indices) {
                val num = list[idx] as? Number ?: return null
                out[idx] = num.toDouble()
            }
            return out
        }

        private fun readDouble(raw: Any?, fallback: Double): Double {
            return (raw as? Number)?.toDouble() ?: fallback
        }

        private fun readInt(raw: Any?, fallback: Int): Int {
            return (raw as? Number)?.toInt() ?: fallback
        }
    }
}

private class MiniJsonParser(private val source: String) {
    private var index = 0

    fun parseValue(): Any? {
        skipWhitespace()
        if (index >= source.length) return null
        return when (source[index]) {
            '{' -> parseObject()
            '[' -> parseArray()
            '"' -> parseString()
            't' -> parseLiteral("true", true)
            'f' -> parseLiteral("false", false)
            'n' -> parseLiteral("null", null)
            else -> parseNumber()
        }
    }

    private fun parseObject(): Map<String, Any?> {
        index += 1 // '{'
        val result = LinkedHashMap<String, Any?>()
        skipWhitespace()
        if (index < source.length && source[index] == '}') {
            index += 1
            return result
        }
        while (index < source.length) {
            skipWhitespace()
            val key = parseString()
            skipWhitespace()
            if (index >= source.length || source[index] != ':') {
                throw IllegalArgumentException("Expected ':' at $index")
            }
            index += 1
            result[key] = parseValue()
            skipWhitespace()
            if (index < source.length && source[index] == ',') {
                index += 1
                continue
            }
            if (index < source.length && source[index] == '}') {
                index += 1
                return result
            }
            throw IllegalArgumentException("Expected ',' or '}' at $index")
        }
        return result
    }

    private fun parseArray(): List<Any?> {
        index += 1 // '['
        val result = ArrayList<Any?>()
        skipWhitespace()
        if (index < source.length && source[index] == ']') {
            index += 1
            return result
        }
        while (index < source.length) {
            result.add(parseValue())
            skipWhitespace()
            if (index < source.length && source[index] == ',') {
                index += 1
                continue
            }
            if (index < source.length && source[index] == ']') {
                index += 1
                return result
            }
            throw IllegalArgumentException("Expected ',' or ']' at $index")
        }
        return result
    }

    private fun parseString(): String {
        if (index >= source.length || source[index] != '"') {
            throw IllegalArgumentException("Expected '\"' at $index")
        }
        index += 1
        val sb = StringBuilder()
        while (index < source.length) {
            val ch = source[index++]
            if (ch == '"') return sb.toString()
            if (ch == '\\' && index < source.length) {
                when (val esc = source[index++]) {
                    '"', '\\', '/' -> sb.append(esc)
                    'b' -> sb.append('\b')
                    'f' -> sb.append('\u000C')
                    'n' -> sb.append('\n')
                    'r' -> sb.append('\r')
                    't' -> sb.append('\t')
                    'u' -> {
                        val end = min(source.length, index + 4)
                        val hex = source.substring(index, end)
                        index = end
                        sb.append(hex.toInt(16).toChar())
                    }
                    else -> sb.append(esc)
                }
            } else {
                sb.append(ch)
            }
        }
        throw IllegalArgumentException("Unterminated string")
    }

    private fun parseLiteral(literal: String, value: Any?): Any? {
        if (source.startsWith(literal, index)) {
            index += literal.length
            return value
        }
        throw IllegalArgumentException("Unexpected token at $index")
    }

    private fun parseNumber(): Double {
        val start = index
        while (index < source.length) {
            val ch = source[index]
            if (ch in '0'..'9' || ch == '-' || ch == '+' || ch == '.' || ch == 'e' || ch == 'E') {
                index += 1
            } else {
                break
            }
        }
        return source.substring(start, index).toDouble()
    }

    private fun skipWhitespace() {
        while (index < source.length && source[index].isWhitespace()) {
            index += 1
        }
    }
}
