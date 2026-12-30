import CoreGraphics
import Foundation

private struct OrbitSpec {
    let radiusX: CGFloat
    let radiusY: CGFloat
    let tilt: CGFloat
    let color: RgbColor
    let phase: Double
    let speed: Double
}

enum LottiePresetExtraRenderer {
    static func drawCheckDetails(
        in context: CGContext,
        radius: CGFloat,
        scale: CGFloat,
        checkDraw: Double,
        progress: Double
    ) {
        if checkDraw > 0 {
            let pt0 = CGPoint(x: -radius * 0.42, y: radius * 0.03)
            let pt1 = CGPoint(x: -radius * 0.10, y: radius * 0.34)
            let pt2 = CGPoint(x: radius * 0.45, y: -radius * 0.28)
            context.setStrokeColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
            context.setLineWidth(max(5.0, scale * 0.044))
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.move(to: pt0)
            let seg1 = CGFloat(min(1.0, max(0.0, checkDraw / 0.42)))
            context.addLine(to: CGPoint(x: pt0.x + (pt1.x - pt0.x) * seg1, y: pt0.y + (pt1.y - pt0.y) * seg1))
            if checkDraw > 0.42 {
                let seg2 = CGFloat(min(1.0, max(0.0, (checkDraw - 0.42) / 0.58)))
                context.addLine(to: CGPoint(x: pt1.x + (pt2.x - pt1.x) * seg2, y: pt1.y + (pt2.y - pt1.y) * seg2))
            }
            context.strokePath()
        }

        guard progress > 0.52 && progress < 0.95 else { return }
        let sparkT = min(1.0, max(0.0, (progress - 0.52) / 0.43))
        context.setStrokeColor(red: 0.65, green: 0.95, blue: 0.82, alpha: CGFloat(sin(sparkT * Double.pi)))
        context.setLineWidth(max(2.0, scale * 0.015))
        for idx in 0..<12 {
            let angle = (CGFloat(idx) / 12.0) * CGFloat.pi * 2.0
            let innerR = radius * CGFloat(1.10 + sparkT * 0.22)
            let outerR = radius * CGFloat(1.22 + sparkT * 0.35)
            context.move(to: CGPoint(x: cos(angle) * innerR, y: sin(angle) * innerR))
            context.addLine(to: CGPoint(x: cos(angle) * outerR, y: sin(angle) * outerR))
        }
        context.strokePath()
    }

    static func drawOrbitalRings(in context: CGContext, params: PresetDrawParams) {
        let center = CGPoint(x: params.width * 0.5, y: params.height * 0.5)
        let scale = min(params.width, params.height)
        let coreR = scale * 0.10
        let colors = LottiePresetRenderer.palette

        context.setFillColor(red: 0.31, green: 0.27, blue: 0.90, alpha: 0.85)
        context.fillEllipse(in: LottiePresetRenderer.circleRect(center: center, radius: coreR))
        context.setFillColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.95)
        context.fillEllipse(in: LottiePresetRenderer.circleRect(center: center, radius: coreR * 0.68))
        context.setFillColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
        context.fillEllipse(in: LottiePresetRenderer.circleRect(center: center, radius: coreR * 0.32))

        let orbits: [OrbitSpec] = [
            OrbitSpec(radiusX: scale * 0.36, radiusY: scale * 0.14, tilt: -0.45, color: colors[0], phase: 0.0, speed: 1.0),
            OrbitSpec(radiusX: scale * 0.33, radiusY: scale * 0.15, tilt: 0.62, color: colors[4], phase: 2.1, speed: -1.0),
            OrbitSpec(radiusX: scale * 0.28, radiusY: scale * 0.12, tilt: 1.57, color: colors[1], phase: 4.2, speed: 2.0)
        ]

        for orbit in orbits {
            drawSingleOrbit(in: context, orbit: orbit, center: center, scale: scale, progress: params.progress)
        }
    }

    static func drawWaveformEq(in context: CGContext, params: PresetDrawParams) {
        let barCount = 15
        let scale = min(params.width, params.height)
        let totalW = params.width * 0.74
        let slotW = totalW / CGFloat(barCount)
        let barW = slotW * 0.62
        let startX = (params.width - totalW) * 0.5 + (slotW - barW) * 0.5
        let centerY = params.height * 0.5
        let maxBarH = params.height * 0.66
        let tau = Double.pi * 2.0

        for idx in 0..<barCount {
            let norm = Double(idx) / Double(barCount - 1)
            let envelope = sin(norm * Double.pi)
            let wave1 = sin(params.progress * tau * 2.0 + Double(idx) * 0.55) * 0.5 + 0.5
            let wave2 = cos(params.progress * tau * 3.0 - Double(idx) * 0.85) * 0.5 + 0.5
            let amp = 0.14 + (0.28 + 0.72 * envelope) * (wave1 * 0.62 + wave2 * 0.38)
            let barH = max(barW, CGFloat(amp) * maxBarH)
            let posX = startX + CGFloat(idx) * slotW
            let posY = centerY - barH * 0.5

            context.setFillColor(
                red: CGFloat(0.22 + norm * 0.74),
                green: CGFloat(0.74 - norm * 0.29),
                blue: CGFloat(0.97 - norm * 0.26),
                alpha: 1.0
            )
            let barRect = CGRect(x: posX, y: posY, width: barW, height: barH)
            let barPath = CGPath(roundedRect: barRect, cornerWidth: barW * 0.5, cornerHeight: barW * 0.5, transform: nil)
            context.addPath(barPath)
            context.fillPath()

            let peakOffset = barH * 0.5 + scale * CGFloat(0.025 + wave1 * 0.025)
            let capH = barW * 0.35
            let capRect = CGRect(x: posX, y: centerY - peakOffset - capH, width: barW, height: capH)
            let capPath = CGPath(roundedRect: capRect, cornerWidth: barW * 0.2, cornerHeight: barW * 0.2, transform: nil)
            context.setFillColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 0.88)
            context.addPath(capPath)
            context.fillPath()
        }
    }

    private static func drawSingleOrbit(
        in context: CGContext,
        orbit: OrbitSpec,
        center: CGPoint,
        scale: CGFloat,
        progress: Double
    ) {
        let tau = Double.pi * 2.0
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: orbit.tilt + CGFloat(sin(progress * tau) * 0.08))
        context.setStrokeColor(red: orbit.color.red, green: orbit.color.green, blue: orbit.color.blue, alpha: 0.48)
        context.setLineWidth(max(2.0, scale * 0.012))
        let ellipse = CGRect(x: -orbit.radiusX, y: -orbit.radiusY, width: orbit.radiusX * 2, height: orbit.radiusY * 2)
        context.strokeEllipse(in: ellipse)

        let headAng = progress * tau * orbit.speed + orbit.phase
        let dir: Double = orbit.speed >= 0 ? 1.0 : -1.0
        for step in stride(from: 10, through: 0, by: -1) {
            let trailAng = headAng - Double(step) * 0.095 * dir
            let pos = CGPoint(x: CGFloat(cos(trailAng)) * orbit.radiusX, y: CGFloat(sin(trailAng)) * orbit.radiusY)
            let depth = CGFloat(0.72 + 0.28 * sin(trailAng))
            let frac = CGFloat(1.0 - Double(step) / 11.0)
            let dotR = scale * (step == 0 ? 0.026 : 0.018 * frac) * depth
            if step == 0 {
                context.setFillColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
            } else {
                context.setFillColor(
                    red: orbit.color.red,
                    green: orbit.color.green,
                    blue: orbit.color.blue,
                    alpha: frac * 0.68
                )
            }
            context.fillEllipse(in: LottiePresetRenderer.circleRect(center: pos, radius: dotR))
        }
        context.restoreGState()
    }
}
