import CoreGraphics
import Foundation

struct InteractiveParticle {
    var posX: Double
    var posY: Double
    var velX: Double
    var velY: Double
    var size: Double
    var angle: Double
    var spin: Double
    var color: RgbColor
    var kind: Int
    var age: Double
    var life: Double
}

struct InteractiveRing {
    var posX: Double
    var posY: Double
    var age: Double
    var life: Double
    var color: RgbColor
}

struct RenderSceneState {
    let preset: LottiePreset
    let document: LottieJsonDocument?
    let progress: Double
    let stackedAlpha: Bool
    let particles: [InteractiveParticle]
    let rings: [InteractiveRing]
}

final class LottieVectorRenderer {
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    func render(in context: CGContext, width: Int, height: Int, state: RenderSceneState) {
        let widthF = CGFloat(width)
        let heightF = CGFloat(height)

        context.setAllowsAntialiasing(true)
        context.setShouldAntialias(true)
        context.interpolationQuality = .high

        context.saveGState()
        context.translateBy(x: 0, y: heightF)
        context.scaleBy(x: 1.0, y: -1.0)

        if !state.stackedAlpha {
            drawStudioBackdrop(in: context, width: widthF, height: heightF)
        }

        if let doc = state.document {
            drawLottieDocument(doc, in: context, width: widthF, height: heightF, progress: state.progress)
        } else {
            let params = PresetDrawParams(
                width: widthF,
                height: heightF,
                progress: state.progress,
                colorSpace: colorSpace
            )
            LottiePresetRenderer.draw(preset: state.preset, in: context, params: params)
        }

        drawInteractiveBursts(in: context, width: widthF, height: heightF, state: state)
        context.restoreGState()
    }

    private func drawStudioBackdrop(in context: CGContext, width: CGFloat, height: CGFloat) {
        let colors = [
            CGColor(colorSpace: colorSpace, components: [0.035, 0.055, 0.102, 1.0]),
            CGColor(colorSpace: colorSpace, components: [0.067, 0.110, 0.204, 1.0])
        ].compactMap { $0 } as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
            context.drawLinearGradient(grad, start: .zero, end: CGPoint(x: width, y: height), options: [])
        }
    }

    private func drawLottieDocument(
        _ doc: LottieJsonDocument,
        in context: CGContext,
        width: CGFloat,
        height: CGFloat,
        progress: Double
    ) {
        let frame = doc.inPoint + progress * (doc.outPoint - doc.inPoint)
        let scale = min(width / CGFloat(doc.width), height / CGFloat(doc.height))
        let offsetX = (width - CGFloat(doc.width) * scale) * 0.5
        let offsetY = (height - CGFloat(doc.height) * scale) * 0.5

        context.saveGState()
        context.translateBy(x: offsetX, y: offsetY)
        context.scaleBy(x: scale, y: scale)

        for layer in doc.layers.reversed() {
            if frame < layer.inPoint || frame > layer.outPoint { continue }
            context.saveGState()
            applyTransform(layer.transform, in: context, frame: frame)
            drawShapeItems(layer.shapes, in: context, frame: frame)
            context.restoreGState()
        }

        context.restoreGState()
    }

    private func applyTransform(_ transform: LottieTransform, in context: CGContext, frame: Double) {
        let pos = transform.position.evaluateVector(at: frame, fallback: [0.0, 0.0])
        let anchor = transform.anchor.evaluateVector(at: frame, fallback: [0.0, 0.0])
        let scale = transform.scale.evaluateVector(at: frame, fallback: [100.0, 100.0])
        let rotation = transform.rotation.evaluateScalar(at: frame, fallback: 0.0)
        let opacity = min(1.0, max(0.0, transform.opacity.evaluateScalar(at: frame, fallback: 100.0) / 100.0))

        context.setAlpha(CGFloat(opacity))
        context.translateBy(x: CGFloat(pos.first ?? 0.0), y: CGFloat(pos.count > 1 ? pos[1] : 0.0))
        if rotation != 0.0 {
            context.rotate(by: CGFloat(rotation * Double.pi / 180.0))
        }
        let scaleX = CGFloat((scale.first ?? 100.0) / 100.0)
        let scaleY = CGFloat((scale.count > 1 ? scale[1] : 100.0) / 100.0)
        context.scaleBy(x: scaleX, y: scaleY)
        context.translateBy(x: -CGFloat(anchor.first ?? 0.0), y: -CGFloat(anchor.count > 1 ? anchor[1] : 0.0))
    }

    private func drawShapeItems(_ items: [LottieShapeItem], in context: CGContext, frame: Double) {
        var geometries: [LottieShapeItem] = []
        var paints: [LottieShapeItem] = []
        var groupTransform: LottieTransform?

        for item in items {
            switch item {
            case .group(let children):
                context.saveGState()
                drawShapeItems(children, in: context, frame: frame)
                context.restoreGState()
            case .transform(let trans):
                groupTransform = trans
            case .fill, .stroke:
                paints.append(item)
            default:
                geometries.append(item)
            }
        }

        if let trans = groupTransform {
            applyTransform(trans, in: context, frame: frame)
        }
        guard !geometries.isEmpty, !paints.isEmpty else { return }

        for paint in paints {
            context.beginPath()
            for geom in geometries {
                traceGeometry(geom, in: context, frame: frame)
            }
            applyPaint(paint, in: context, frame: frame)
        }
    }

    private func traceGeometry(_ item: LottieShapeItem, in context: CGContext, frame: Double) {
        switch item {
        case .ellipse(let position, let size):
            context.addEllipse(in: evalCenteredRect(position: position, size: size, frame: frame))
        case .rect(let position, let size, let radius):
            let rect = evalCenteredRect(position: position, size: size, frame: frame)
            let rawRad = max(0.0, CGFloat(radius.evaluateScalar(at: frame, fallback: 0.0)))
            let rad = min(rawRad, min(rect.width, rect.height) * 0.5)
            context.addPath(CGPath(roundedRect: rect, cornerWidth: rad, cornerHeight: rad, transform: nil))
        case .polystar(let spec):
            tracePolystar(spec, in: context, frame: frame)
        case .path(let bezier):
            traceBezierPath(bezier, in: context)
        default:
            break
        }
    }

    private func evalCenteredRect(position: LottieProperty, size: LottieProperty, frame: Double) -> CGRect {
        let pos = position.evaluateVector(at: frame, fallback: [0.0, 0.0])
        let dim = size.evaluateVector(at: frame, fallback: [100.0, 100.0])
        let wid = abs(CGFloat(dim.first ?? 0.0))
        let hgt = abs(CGFloat(dim.count > 1 ? dim[1] : 0.0))
        let posX = CGFloat(pos.first ?? 0.0) - wid * 0.5
        let posY = CGFloat(pos.count > 1 ? pos[1] : 0.0) - hgt * 0.5
        return CGRect(x: posX, y: posY, width: wid, height: hgt)
    }

    private func tracePolystar(_ spec: LottiePolystarSpec, in context: CGContext, frame: Double) {
        let pos = spec.position.evaluateVector(at: frame, fallback: [0.0, 0.0])
        let count = max(3, Int(round(spec.points.evaluateScalar(at: frame, fallback: 5.0))))
        let outerR = CGFloat(spec.outerRadius.evaluateScalar(at: frame, fallback: 60.0))
        let innerR = spec.isPolygon
            ? outerR
            : CGFloat(spec.innerRadius.evaluateScalar(at: frame, fallback: Double(outerR) * 0.48))
        let rotRad = CGFloat(spec.rotation.evaluateScalar(at: frame, fallback: 0.0) * Double.pi / 180.0)
        context.saveGState()
        context.translateBy(x: CGFloat(pos.first ?? 0.0), y: CGFloat(pos.count > 1 ? pos[1] : 0.0))
        context.rotate(by: rotRad)
        LottiePresetRenderer.traceStar(in: context, center: .zero, points: count, outerR: outerR, innerR: innerR)
        context.restoreGState()
    }

    private func traceBezierPath(_ bezier: LottieBezierPath, in context: CGContext) {
        let verts = bezier.vertices
        guard let first = verts.first, verts.count >= 2 else { return }
        context.move(to: first)
        for idx in 1..<verts.count {
            let prev = verts[idx - 1]
            let curr = verts[idx]
            let outTan = idx - 1 < bezier.outTangents.count ? bezier.outTangents[idx - 1] : .zero
            let inTan = idx < bezier.inTangents.count ? bezier.inTangents[idx] : .zero
            context.addCurve(
                to: curr,
                control1: CGPoint(x: prev.x + outTan.x, y: prev.y + outTan.y),
                control2: CGPoint(x: curr.x + inTan.x, y: curr.y + inTan.y)
            )
        }
        if bezier.closed, let last = verts.last {
            let outTan = verts.count - 1 < bezier.outTangents.count ? bezier.outTangents[verts.count - 1] : .zero
            let inTan = bezier.inTangents.first ?? .zero
            context.addCurve(
                to: first,
                control1: CGPoint(x: last.x + outTan.x, y: last.y + outTan.y),
                control2: CGPoint(x: first.x + inTan.x, y: first.y + inTan.y)
            )
            context.closePath()
        }
    }

    private func applyPaint(_ item: LottieShapeItem, in context: CGContext, frame: Double) {
        switch item {
        case .fill(let color, let opacity):
            let rgb = evalRgb(color, frame: frame)
            let alpha = CGFloat(min(1.0, max(0.0, opacity.evaluateScalar(at: frame, fallback: 100.0) / 100.0)))
            context.setFillColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
            context.fillPath()
        case .stroke(let spec):
            let rgb = evalRgb(spec.color, frame: frame)
            let alpha = CGFloat(min(1.0, max(0.0, spec.opacity.evaluateScalar(at: frame, fallback: 100.0) / 100.0)))
            context.setStrokeColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
            context.setLineWidth(max(0.5, CGFloat(spec.width.evaluateScalar(at: frame, fallback: 2.0))))
            context.setLineCap(spec.lineCap == 2 ? .round : (spec.lineCap == 3 ? .square : .butt))
            context.setLineJoin(spec.lineJoin == 2 ? .round : (spec.lineJoin == 3 ? .bevel : .miter))
            context.strokePath()
        default:
            break
        }
    }

    private func evalRgb(_ prop: LottieProperty, frame: Double) -> RgbColor {
        let vec = prop.evaluateVector(at: frame, fallback: [1.0, 1.0, 1.0])
        return RgbColor(
            red: CGFloat(min(1.0, max(0.0, vec.first ?? 1.0))),
            green: CGFloat(min(1.0, max(0.0, vec.count > 1 ? vec[1] : 1.0))),
            blue: CGFloat(min(1.0, max(0.0, vec.count > 2 ? vec[2] : 1.0)))
        )
    }
}

private extension LottieVectorRenderer {
    func drawInteractiveBursts(in context: CGContext, width: CGFloat, height: CGFloat, state: RenderSceneState) {
        let scale = min(width, height)
        for ring in state.rings {
            let norm = min(1.0, max(0.0, ring.age / max(0.01, ring.life)))
            let radius = scale * CGFloat(0.03 + LottiePresetRenderer.easeOutCubic(norm) * 0.28)
            let center = CGPoint(x: CGFloat(ring.posX) * width, y: CGFloat(ring.posY) * height)
            context.setStrokeColor(
                red: ring.color.red,
                green: ring.color.green,
                blue: ring.color.blue,
                alpha: CGFloat((1.0 - norm) * 0.85)
            )
            context.setLineWidth(max(2.0, scale * 0.014 * CGFloat(1.0 - norm * 0.6)))
            context.strokeEllipse(in: LottiePresetRenderer.circleRect(center: center, radius: radius))
        }
        for particle in state.particles {
            drawParticle(particle, in: context, width: width, height: height)
        }
    }

    func drawParticle(_ particle: InteractiveParticle, in context: CGContext, width: CGFloat, height: CGFloat) {
        let norm = min(1.0, max(0.0, particle.age / max(0.01, particle.life)))
        let size = CGFloat(particle.size)
        context.saveGState()
        context.translateBy(x: CGFloat(particle.posX) * width, y: CGFloat(particle.posY) * height)
        context.rotate(by: CGFloat(particle.angle))
        context.setFillColor(
            red: particle.color.red,
            green: particle.color.green,
            blue: particle.color.blue,
            alpha: CGFloat(1.0 - norm)
        )
        if particle.kind == 0 {
            context.fill(CGRect(x: -size * 0.8, y: -size * 0.35, width: size * 1.6, height: size * 0.7))
        } else if particle.kind == 1 {
            context.fillEllipse(in: LottiePresetRenderer.circleRect(center: .zero, radius: size * 0.45))
        } else {
            context.move(to: CGPoint(x: 0, y: -size * 0.65))
            context.addLine(to: CGPoint(x: size * 0.6, y: size * 0.55))
            context.addLine(to: CGPoint(x: -size * 0.6, y: size * 0.55))
            context.closePath()
            context.fillPath()
        }
        context.restoreGState()
    }
}
