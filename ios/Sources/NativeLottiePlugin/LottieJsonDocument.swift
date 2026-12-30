import CoreGraphics
import Foundation

public struct LottieKeyframe: Sendable {
    public let time: Double
    public let startValues: [Double]
    public let endValues: [Double]?
    public let outX: Double
    public let outY: Double
    public let inX: Double
    public let inY: Double
    public let hold: Bool
}

public enum LottieProperty: Sendable {
    case staticValues([Double])
    case keyframes([LottieKeyframe])

    public func evaluateVector(at frame: Double, fallback: [Double]) -> [Double] {
        switch self {
        case .staticValues(let values):
            return values.isEmpty ? fallback : values
        case .keyframes(let frames):
            return Self.interpolate(frames: frames, at: frame, fallback: fallback)
        }
    }

    public func evaluateScalar(at frame: Double, fallback: Double) -> Double {
        let values = evaluateVector(at: frame, fallback: [fallback])
        return values.first ?? fallback
    }

    private static func interpolate(frames: [LottieKeyframe], at frame: Double, fallback: [Double]) -> [Double] {
        guard let first = frames.first, let last = frames.last else { return fallback }
        if frame <= first.time { return first.startValues.isEmpty ? fallback : first.startValues }
        if frame >= last.time {
            return last.startValues.isEmpty ? (last.endValues ?? fallback) : last.startValues
        }
        for idx in 0..<(frames.count - 1) {
            let current = frames[idx]
            let next = frames[idx + 1]
            if frame >= current.time && frame <= next.time {
                return blendSegment(current: current, next: next, frame: frame, fallback: fallback)
            }
        }
        return last.startValues.isEmpty ? fallback : last.startValues
    }

    private static func blendSegment(
        current: LottieKeyframe,
        next: LottieKeyframe,
        frame: Double,
        fallback: [Double]
    ) -> [Double] {
        let startVec = current.startValues.isEmpty ? fallback : current.startValues
        if current.hold { return startVec }
        let endVec = current.endValues ?? (next.startValues.isEmpty ? startVec : next.startValues)
        let span = max(0.00001, next.time - current.time)
        let linear = min(1.0, max(0.0, (frame - current.time) / span))
        let eased = sampleCubic(
            progress: linear,
            outX: current.outX,
            outY: current.outY,
            inX: current.inX,
            inY: current.inY
        )
        let count = max(startVec.count, endVec.count)
        return (0..<count).map { comp in
            let startComp = comp < startVec.count ? startVec[comp] : 0.0
            let endComp = comp < endVec.count ? endVec[comp] : startComp
            return startComp + (endComp - startComp) * eased
        }
    }

    private static func sampleCubic(progress: Double, outX: Double, outY: Double, inX: Double, inY: Double) -> Double {
        if progress <= 0.0 { return 0.0 }
        if progress >= 1.0 { return 1.0 }
        var param = progress
        for _ in 0..<5 {
            let inv = 1.0 - param
            let sampleX = 3.0 * inv * inv * param * outX + 3.0 * inv * param * param * inX + param * param * param
            let slope = 3.0 * inv * inv * outX
                + 6.0 * inv * param * (inX - outX)
                + 3.0 * param * param * (1.0 - inX)
            if abs(slope) < 0.00001 { break }
            param = min(1.0, max(0.0, param - (sampleX - progress) / slope))
        }
        let inv = 1.0 - param
        return 3.0 * inv * inv * param * outY + 3.0 * inv * param * param * inY + param * param * param
    }
}

public struct LottieTransform: Sendable {
    public let anchor: LottieProperty
    public let position: LottieProperty
    public let scale: LottieProperty
    public let rotation: LottieProperty
    public let opacity: LottieProperty
}

public struct LottieBezierPath: Sendable {
    public let vertices: [CGPoint]
    public let inTangents: [CGPoint]
    public let outTangents: [CGPoint]
    public let closed: Bool
}

public struct LottiePolystarSpec: Sendable {
    public let position: LottieProperty
    public let points: LottieProperty
    public let outerRadius: LottieProperty
    public let innerRadius: LottieProperty
    public let rotation: LottieProperty
    public let isPolygon: Bool
}

public struct LottieStrokeSpec: Sendable {
    public let color: LottieProperty
    public let opacity: LottieProperty
    public let width: LottieProperty
    public let lineCap: Int
    public let lineJoin: Int
}

public indirect enum LottieShapeItem: Sendable {
    case group([LottieShapeItem])
    case transform(LottieTransform)
    case ellipse(position: LottieProperty, size: LottieProperty)
    case rect(position: LottieProperty, size: LottieProperty, radius: LottieProperty)
    case polystar(LottiePolystarSpec)
    case path(LottieBezierPath)
    case fill(color: LottieProperty, opacity: LottieProperty)
    case stroke(LottieStrokeSpec)
}

public struct LottieLayer: Sendable {
    public let inPoint: Double
    public let outPoint: Double
    public let transform: LottieTransform
    public let shapes: [LottieShapeItem]
}

public struct LottieJsonDocument: Sendable {
    public let width: Double
    public let height: Double
    public let frameRate: Double
    public let inPoint: Double
    public let outPoint: Double
    public let layers: [LottieLayer]

    public var durationSeconds: Double {
        return max(0.25, (outPoint - inPoint) / max(1.0, frameRate))
    }

    public static func parse(_ jsonString: String) -> LottieJsonDocument? {
        guard let data = jsonString.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        let width = max(1.0, readDouble(root["w"], fallback: 512.0))
        let height = max(1.0, readDouble(root["h"], fallback: 512.0))
        let frameRate = max(1.0, readDouble(root["fr"], fallback: 60.0))
        let inPoint = readDouble(root["ip"], fallback: 0.0)
        let rawOut = readDouble(root["op"], fallback: inPoint + frameRate * 2.0)
        let outPoint = rawOut > inPoint ? rawOut : inPoint + frameRate * 2.0
        let rawLayers = root["layers"] as? [[String: Any]] ?? []
        let parsedLayers = rawLayers.compactMap { parseLayer($0, defaultIn: inPoint, defaultOut: outPoint) }
        return LottieJsonDocument(
            width: width,
            height: height,
            frameRate: frameRate,
            inPoint: inPoint,
            outPoint: outPoint,
            layers: parsedLayers
        )
    }

    private static func parseLayer(
        _ dict: [String: Any],
        defaultIn: Double,
        defaultOut: Double
    ) -> LottieLayer? {
        if (dict["hd"] as? Bool) == true { return nil }
        guard readInt(dict["ty"], fallback: -1) == 4 else { return nil }
        let rawShapes = dict["shapes"] as? [[String: Any]] ?? []
        let shapes = rawShapes.compactMap { parseShapeItem($0) }
        guard !shapes.isEmpty else { return nil }
        let transform = parseTransform(dict["ks"] as? [String: Any])
        return LottieLayer(
            inPoint: readDouble(dict["ip"], fallback: defaultIn),
            outPoint: readDouble(dict["op"], fallback: defaultOut),
            transform: transform,
            shapes: shapes
        )
    }

    private static func parseTransform(_ dict: [String: Any]?) -> LottieTransform {
        return LottieTransform(
            anchor: parseProperty(dict?["a"], fallback: [0.0, 0.0]),
            position: parseProperty(dict?["p"], fallback: [0.0, 0.0]),
            scale: parseProperty(dict?["s"], fallback: [100.0, 100.0]),
            rotation: parseProperty(dict?["r"], fallback: [0.0]),
            opacity: parseProperty(dict?["o"], fallback: [100.0])
        )
    }

    private static func parseShapeItem(_ dict: [String: Any]) -> LottieShapeItem? {
        guard let itemType = dict["ty"] as? String else { return nil }
        if itemType == "gr" {
            let children = (dict["it"] as? [[String: Any]] ?? []).compactMap { parseShapeItem($0) }
            return .group(children)
        }
        if itemType == "tr" {
            return .transform(parseTransform(dict))
        }
        if let paint = parsePaintItem(itemType: itemType, dict: dict) {
            return paint
        }
        return parseGeometryItem(itemType: itemType, dict: dict)
    }

    private static func parsePaintItem(itemType: String, dict: [String: Any]) -> LottieShapeItem? {
        if itemType == "fl" {
            return .fill(
                color: parseProperty(dict["c"], fallback: [1.0, 1.0, 1.0]),
                opacity: parseProperty(dict["o"], fallback: [100.0])
            )
        }
        if itemType == "st" {
            let spec = LottieStrokeSpec(
                color: parseProperty(dict["c"], fallback: [1.0, 1.0, 1.0]),
                opacity: parseProperty(dict["o"], fallback: [100.0]),
                width: parseProperty(dict["w"], fallback: [2.0]),
                lineCap: readInt(dict["lc"], fallback: 1),
                lineJoin: readInt(dict["lj"], fallback: 1)
            )
            return .stroke(spec)
        }
        return nil
    }

    private static func parseGeometryItem(itemType: String, dict: [String: Any]) -> LottieShapeItem? {
        switch itemType {
        case "el":
            return .ellipse(
                position: parseProperty(dict["p"], fallback: [0.0, 0.0]),
                size: parseProperty(dict["s"], fallback: [100.0, 100.0])
            )
        case "rc":
            return .rect(
                position: parseProperty(dict["p"], fallback: [0.0, 0.0]),
                size: parseProperty(dict["s"], fallback: [100.0, 100.0]),
                radius: parseProperty(dict["r"], fallback: [0.0])
            )
        case "sr":
            let spec = LottiePolystarSpec(
                position: parseProperty(dict["p"], fallback: [0.0, 0.0]),
                points: parseProperty(dict["pt"], fallback: [5.0]),
                outerRadius: parseProperty(dict["or"], fallback: [60.0]),
                innerRadius: parseProperty(dict["ir"], fallback: [28.0]),
                rotation: parseProperty(dict["r"], fallback: [0.0]),
                isPolygon: readInt(dict["sy"], fallback: 1) == 2
            )
            return .polystar(spec)
        case "sh":
            guard let bezier = parseBezierPath(dict["ks"] as? [String: Any]) else { return nil }
            return .path(bezier)
        default:
            return nil
        }
    }

    private static func parseBezierPath(_ ksDict: [String: Any]?) -> LottieBezierPath? {
        guard let rawK = ksDict?["k"] else { return nil }
        let shapeDict: [String: Any]?
        if let direct = rawK as? [String: Any] {
            shapeDict = direct
        } else if let keyArray = rawK as? [[String: Any]],
                  let startShapes = keyArray.first?["s"] as? [[String: Any]] {
            shapeDict = startShapes.first
        } else {
            shapeDict = nil
        }
        guard let data = shapeDict else { return nil }
        let verts = readPoints(data["v"])
        guard verts.count >= 2 else { return nil }
        return LottieBezierPath(
            vertices: verts,
            inTangents: readPoints(data["i"]),
            outTangents: readPoints(data["o"]),
            closed: (data["c"] as? Bool) ?? false
        )
    }

    private static func parseProperty(_ rawValue: Any?, fallback: [Double]) -> LottieProperty {
        guard let propDict = rawValue as? [String: Any], let rawK = propDict["k"] else {
            return .staticValues(fallback)
        }
        if let scalar = readOptionalDouble(rawK) {
            return .staticValues([scalar])
        }
        if let numbers = readDoubleArray(rawK), !numbers.isEmpty {
            return .staticValues(numbers)
        }
        if let keyDicts = rawK as? [[String: Any]] {
            let frames = keyDicts.map { parseKeyframe($0) }
            if !frames.isEmpty { return .keyframes(frames) }
        }
        return .staticValues(fallback)
    }

    private static func parseKeyframe(_ dict: [String: Any]) -> LottieKeyframe {
        let outDict = dict["o"] as? [String: Any]
        let inDict = dict["i"] as? [String: Any]
        return LottieKeyframe(
            time: readDouble(dict["t"], fallback: 0.0),
            startValues: readDoubleArray(dict["s"]) ?? [],
            endValues: readDoubleArray(dict["e"]),
            outX: readAxis(outDict?["x"], fallback: 0.33),
            outY: readAxis(outDict?["y"], fallback: 0.33),
            inX: readAxis(inDict?["x"], fallback: 0.67),
            inY: readAxis(inDict?["y"], fallback: 0.67),
            hold: readInt(dict["h"], fallback: 0) == 1
        )
    }

    private static func readAxis(_ value: Any?, fallback: Double) -> Double {
        if let scalar = readOptionalDouble(value) { return scalar }
        if let array = readDoubleArray(value), let first = array.first { return first }
        return fallback
    }

    private static func readPoints(_ rawValue: Any?) -> [CGPoint] {
        guard let pairs = rawValue as? [[Any]] else { return [] }
        return pairs.compactMap { pair in
            guard pair.count >= 2,
                  let pointX = readOptionalDouble(pair[0]),
                  let pointY = readOptionalDouble(pair[1]) else {
                return nil
            }
            return CGPoint(x: pointX, y: pointY)
        }
    }

    private static func readDoubleArray(_ rawValue: Any?) -> [Double]? {
        guard let array = rawValue as? [Any] else { return nil }
        var out: [Double] = []
        for elem in array {
            guard let num = readOptionalDouble(elem) else { return nil }
            out.append(num)
        }
        return out
    }

    private static func readOptionalDouble(_ rawValue: Any?) -> Double? {
        if let dbl = rawValue as? Double { return dbl }
        if let num = rawValue as? NSNumber { return num.doubleValue }
        return nil
    }

    private static func readDouble(_ rawValue: Any?, fallback: Double) -> Double {
        return readOptionalDouble(rawValue) ?? fallback
    }

    private static func readInt(_ rawValue: Any?, fallback: Int) -> Int {
        if let intVal = rawValue as? Int { return intVal }
        if let num = rawValue as? NSNumber { return num.intValue }
        return fallback
    }
}
