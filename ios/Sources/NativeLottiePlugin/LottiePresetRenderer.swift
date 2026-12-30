import CoreGraphics
import Foundation

struct RgbColor {
    let red: CGFloat
    let green: CGFloat
    let blue: CGFloat
}

struct PresetDrawParams {
    let width: CGFloat
    let height: CGFloat
    let progress: Double
    let colorSpace: CGColorSpace
}

enum LottiePresetRenderer {
    static let palette: [RgbColor] = [
        RgbColor(red: 0.22, green: 0.74, blue: 0.97),
        RgbColor(red: 0.96, green: 0.45, blue: 0.71),
        RgbColor(red: 0.98, green: 0.75, blue: 0.14),
        RgbColor(red: 0.20, green: 0.83, blue: 0.60),
        RgbColor(red: 0.65, green: 0.55, blue: 0.98),
        RgbColor(red: 0.98, green: 0.44, blue: 0.52),
        RgbColor(red: 0.38, green: 0.65, blue: 0.98)
    ]

    static func draw(preset: LottiePreset, in context: CGContext, params: PresetDrawParams) {
        switch preset {
        case .confettiBurst:
            drawConfettiBurst(in: context, params: params)
        case .pulseLoader:
            drawPulseLoader(in: context, params: params)
        case .successCheck:
            drawSuccessCheck(in: context, params: params)
        case .orbitalRings:
            LottiePresetExtraRenderer.drawOrbitalRings(in: context, params: params)
        case .waveformEq:
            LottiePresetExtraRenderer.drawWaveformEq(in: context, params: params)
        }
    }

    static func traceStar(in context: CGContext, center: CGPoint, points: Int, outerR: CGFloat, innerR: CGFloat) {
        let total = max(3, points) * 2
        for idx in 0..<total {
            let radius = idx % 2 == 0 ? outerR : innerR
            let angle = -CGFloat.pi * 0.5 + (CGFloat(idx) / CGFloat(total)) * CGFloat.pi * 2.0
            let pos = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if idx == 0 {
                context.move(to: pos)
            } else {
                context.addLine(to: pos)
            }
        }
        context.closePath()
    }

    static func easeOutCubic(_ value: Double) -> Double {
        let clamped = min(1.0, max(0.0, value))
        let inv = 1.0 - clamped
        return 1.0 - inv * inv * inv
    }

    static func hash01(_ seed: Double) -> Double {
        let raw = sin(seed * 12.9898 + 78.233) * 43758.5453
        return raw - floor(raw)
    }

    static func circleRect(center: CGPoint, radius: CGFloat) -> CGRect {
        return CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    private static func easeOutBack(_ value: Double) -> Double {
        let clamped = min(1.0, max(0.0, value))
        let coeff = 1.70158
        let shifted = clamped - 1.0
        return 1.0 + (coeff + 1.0) * shifted * shifted * shifted + coeff * shifted * shifted
    }

    private static func drawConfettiBurst(in context: CGContext, params: PresetDrawParams) {
        let center = CGPoint(x: params.width * 0.5, y: params.height * 0.52)
        let scale = min(params.width, params.height)
        let prog = params.progress

        if prog < 0.55 {
            let ringT = easeOutCubic(prog / 0.55)
            let ringAlpha = CGFloat(max(0.0, 1.0 - prog / 0.55) * 0.85)
            context.setStrokeColor(red: 0.22, green: 0.74, blue: 0.97, alpha: ringAlpha)
            context.setLineWidth(max(2.0, scale * 0.018 * CGFloat(1.0 - ringT * 0.7)))
            let radius = scale * CGFloat(0.06 + ringT * 0.36)
            context.strokeEllipse(in: circleRect(center: center, radius: radius))
        }

        drawConfettiStar(in: context, center: center, scale: scale, progress: prog)
        drawConfettiPieces(in: context, center: center, scale: scale, progress: prog)
    }

    private static func drawConfettiStar(in context: CGContext, center: CGPoint, scale: CGFloat, progress: Double) {
        let pop = CGFloat(easeOutBack(min(1.0, progress * 3.5)))
        let fade = CGFloat(progress > 0.82 ? max(0.0, (1.0 - progress) / 0.18) : 1.0)
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: pop, y: pop)
        context.rotate(by: CGFloat(progress * Double.pi * 0.5))
        context.setFillColor(red: 0.98, green: 0.75, blue: 0.14, alpha: fade)
        traceStar(in: context, center: .zero, points: 5, outerR: scale * 0.11, innerR: scale * 0.048)
        context.fillPath()
        context.restoreGState()
    }

    private static func drawConfettiPieces(in context: CGContext, center: CGPoint, scale: CGFloat, progress: Double) {
        for idx in 0..<44 {
            let seed = Double(idx)
            let delay = hash01(seed * 1.7) * 0.14
            let local = min(1.0, max(0.0, (progress - delay) / (1.0 - delay)))
            if local <= 0.0 { continue }

            let angle = (seed / 44.0) * Double.pi * 2.0 + (hash01(seed * 3.9) - 0.5) * 0.35
            let vel = (0.28 + hash01(seed * 5.3) * 0.38) * Double(scale)
            let drag = 1.0 - exp(-local * 2.8)
            let posX = center.x + CGFloat(cos(angle) * vel * drag)
            let posY = center.y + CGFloat(sin(angle) * vel * drag + Double(scale) * 0.34 * local * local)
            let alpha = CGFloat(local > 0.72 ? max(0.0, (1.0 - local) / 0.28) : 1.0)
            let rot = CGFloat(angle + local * (4.0 + hash01(seed * 9.1) * 8.0))
            let flip = CGFloat(max(0.25, abs(cos(local * 11.0 + seed))))
            let color = palette[idx % palette.count]
            let size = scale * CGFloat(0.02 + hash01(seed * 6.7) * 0.022)

            context.saveGState()
            context.translateBy(x: posX, y: posY)
            context.rotate(by: rot)
            context.scaleBy(x: 1.0, y: flip)
            context.setFillColor(red: color.red, green: color.green, blue: color.blue, alpha: alpha)
            drawPieceShape(in: context, kind: idx % 3, size: size)
            context.restoreGState()
        }
    }

    private static func drawPieceShape(in context: CGContext, kind: Int, size: CGFloat) {
        if kind == 0 {
            let rect = CGRect(x: -size * 0.9, y: -size * 0.35, width: size * 1.8, height: size * 0.7)
            let path = CGPath(roundedRect: rect, cornerWidth: size * 0.25, cornerHeight: size * 0.25, transform: nil)
            context.addPath(path)
            context.fillPath()
        } else if kind == 1 {
            context.fillEllipse(in: circleRect(center: .zero, radius: size * 0.48))
        } else {
            context.move(to: CGPoint(x: 0, y: -size * 0.7))
            context.addLine(to: CGPoint(x: size * 0.65, y: size * 0.55))
            context.addLine(to: CGPoint(x: -size * 0.65, y: size * 0.55))
            context.closePath()
            context.fillPath()
        }
    }

    private static func drawPulseLoader(in context: CGContext, params: PresetDrawParams) {
        let center = CGPoint(x: params.width * 0.5, y: params.height * 0.5)
        let scale = min(params.width, params.height)
        let tau = Double.pi * 2.0

        for ring in 0..<4 {
            let phase = (params.progress + Double(ring) * 0.25).truncatingRemainder(dividingBy: 1.0)
            let eased = easeOutCubic(phase)
            let radius = scale * CGFloat(0.08 + eased * 0.34)
            let alpha = CGFloat(pow(1.0 - phase, 1.5) * 0.9)
            context.setStrokeColor(red: 0.22, green: 0.74, blue: 0.97, alpha: alpha)
            context.setLineWidth(max(2.0, scale * 0.016 * CGFloat(1.0 - phase * 0.65)))
            context.strokeEllipse(in: circleRect(center: center, radius: radius))
        }

        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: CGFloat(params.progress * tau))
        context.setStrokeColor(red: 0.65, green: 0.55, blue: 0.98, alpha: 1.0)
        context.setLineCap(.round)
        context.setLineWidth(max(3.0, scale * 0.022))
        context.addArc(center: .zero, radius: scale * 0.2, startAngle: 0, endAngle: CGFloat.pi * 1.15, clockwise: false)
        context.strokePath()
        context.restoreGState()

        drawPulseDotsAndCore(in: context, center: center, scale: scale, params: params)
    }

    private static func drawPulseDotsAndCore(
        in context: CGContext,
        center: CGPoint,
        scale: CGFloat,
        params: PresetDrawParams
    ) {
        let tau = Double.pi * 2.0
        for dot in 0..<6 {
            let angle = params.progress * tau + (Double(dot) / 6.0) * tau
            let orbitR = scale * CGFloat(0.26 + 0.025 * sin(params.progress * tau * 2.0 + Double(dot)))
            let pos = CGPoint(x: center.x + CGFloat(cos(angle)) * orbitR, y: center.y + CGFloat(sin(angle)) * orbitR)
            let dotR = scale * CGFloat(0.014 + 0.006 * sin(params.progress * tau + Double(dot) * 1.1))
            let color = dot % 2 == 0 ? palette[0] : palette[3]
            context.setFillColor(red: color.red, green: color.green, blue: color.blue, alpha: 1.0)
            context.fillEllipse(in: circleRect(center: pos, radius: dotR))
        }

        let coreR = scale * CGFloat(0.105 * (1.0 + 0.12 * sin(params.progress * tau)))
        let colors = [
            CGColor(colorSpace: params.colorSpace, components: [1.0, 1.0, 1.0, 1.0]),
            CGColor(colorSpace: params.colorSpace, components: [0.22, 0.74, 0.97, 1.0]),
            CGColor(colorSpace: params.colorSpace, components: [0.39, 0.40, 0.95, 0.95]),
            CGColor(colorSpace: params.colorSpace, components: [0.39, 0.40, 0.95, 0.0])
        ].compactMap { $0 } as CFArray
        if let grad = CGGradient(colorsSpace: params.colorSpace, colors: colors, locations: [0.0, 0.35, 0.75, 1.0]) {
            let start = CGPoint(x: center.x - coreR * 0.3, y: center.y - coreR * 0.3)
            context.drawRadialGradient(
                grad,
                startCenter: start,
                startRadius: coreR * 0.1,
                endCenter: center,
                endRadius: coreR * 1.25,
                options: []
            )
        }
    }

    private static func drawSuccessCheck(in context: CGContext, params: PresetDrawParams) {
        let center = CGPoint(x: params.width * 0.5, y: params.height * 0.5)
        let scale = min(params.width, params.height)
        let radius = scale * 0.27
        let prog = params.progress
        let ringDraw = easeOutCubic(min(1.0, max(0.0, prog / 0.42)))
        let fillAlpha = CGFloat(easeOutCubic(min(1.0, max(0.0, (prog - 0.25) / 0.22))))
        let checkDraw = easeOutCubic(min(1.0, max(0.0, (prog - 0.36) / 0.30)))
        let bounce = prog > 0.6 && prog < 0.85
            ? CGFloat(1.0 + 0.06 * sin(((prog - 0.6) / 0.25) * Double.pi))
            : 1.0

        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: bounce, y: bounce)

        if fillAlpha > 0 {
            context.setFillColor(red: 0.06, green: 0.72, blue: 0.50, alpha: fillAlpha * 0.24)
            context.fillEllipse(in: circleRect(center: .zero, radius: radius * 1.22))
            context.setFillColor(red: 0.08, green: 0.71, blue: 0.48, alpha: fillAlpha * 0.95)
            context.fillEllipse(in: circleRect(center: .zero, radius: radius * 0.92))
        }

        context.setStrokeColor(red: 0.43, green: 0.91, blue: 0.72, alpha: 1.0)
        context.setLineWidth(max(4.0, scale * 0.03))
        context.setLineCap(.round)
        let startAng = -CGFloat.pi * 0.5
        let endAng = startAng + CGFloat(ringDraw * Double.pi * 2.0)
        context.addArc(center: .zero, radius: radius, startAngle: startAng, endAngle: endAng, clockwise: false)
        context.strokePath()

        LottiePresetExtraRenderer.drawCheckDetails(
            in: context,
            radius: radius,
            scale: scale,
            checkDraw: checkDraw,
            progress: prog
        )
        context.restoreGState()
    }
}
