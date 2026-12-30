#if canImport(CapgoNativeSurfaceCore)
import CapgoNativeSurfaceCore
#elseif canImport(CapgoCapacitorNativeSurface)
import CapgoCapacitorNativeSurface
#endif
import CoreGraphics
import CoreVideo
import Foundation
import QuartzCore

public final class NativeLottieProducer: NSObject, NativeSurfaceProducer {
    public let producerType = "native-lottie"

    private let renderQueue = DispatchQueue(label: "app.capgo.nativelottie.render", qos: .userInteractive)
    private let renderer = LottieVectorRenderer()
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    private weak var sink: NativeSurfaceSink?
    private var config: NativeSurfaceConfig?
    private var renderTimer: DispatchSourceTimer?
    private var pixelBufferPool: CVPixelBufferPool?
    private var poolWidth = 0
    private var poolHeight = 0
    private var isStopped = true

    private var preset: LottiePreset = .confettiBurst
    private var document: LottieJsonDocument?
    private var loop = true
    private var speed = 1.0
    private var isPlaying = true
    private var progress = 0.0
    private var lastTickTime: CFTimeInterval = 0
    private var burstSeed: Int = 0

    private var isScrubbing = false
    private var dragStartX: Double = 0.5
    private var dragStartProgress: Double = 0.0
    private var particles: [InteractiveParticle] = []
    private var rings: [InteractiveRing] = []

    public func start(config: NativeSurfaceConfig, sink: NativeSurfaceSink) throws {
        renderQueue.sync {
            self.stopLocked()
            self.config = config
            self.sink = sink
            self.isStopped = false
            self.applyLoadPayload(config.options)
            self.lastTickTime = CACurrentMediaTime()
            self.startTimerLocked(fps: config.fps)
            self.renderAndPushLocked()
        }
    }

    public func stop() {
        renderQueue.sync {
            self.stopLocked()
        }
    }

    public func resize(width: Int, height: Int) {
        renderQueue.async { [weak self] in
            guard let self = self, !self.isStopped, let current = self.config else { return }
            self.config = NativeSurfaceConfig(
                surfaceId: current.surfaceId,
                width: width,
                height: height,
                fps: current.fps,
                bitrate: current.bitrate,
                stackedAlpha: current.stackedAlpha,
                options: current.options
            )
            self.pixelBufferPool = nil
            self.renderAndPushLocked()
        }
    }

    public func handleInput(_ event: SurfaceInputEvent) {
        renderQueue.async { [weak self] in
            guard let self = self, !self.isStopped else { return }
            self.processInputLocked(event)
        }
    }

    public func handleCommand(_ command: String, payload: [String: String]) -> [String: Any]? {
        return renderQueue.sync {
            return self.executeCommandLocked(command, payload: payload)
        }
    }

    private func processInputLocked(_ event: SurfaceInputEvent) {
        switch event.type {
        case .pointerDown:
            let normX = min(1.0, max(0.0, Double(event.x)))
            let normY = min(1.0, max(0.0, Double(event.y)))
            isScrubbing = true
            dragStartX = normX
            dragStartProgress = progress
            spawnBurstLocked(posX: normX, posY: normY)
        case .pointerMove:
            guard isScrubbing else { return }
            let normX = min(1.0, max(0.0, Double(event.x)))
            let delta = normX - dragStartX
            if abs(delta) > 0.015 {
                let wrapped = (dragStartProgress + delta).truncatingRemainder(dividingBy: 1.0)
                progress = wrapped < 0.0 ? wrapped + 1.0 : wrapped
            }
        case .pointerUp, .pointerCancel:
            isScrubbing = false
        default:
            break
        }
    }

    private func executeCommandLocked(_ command: String, payload: [String: String]) -> [String: Any]? {
        switch command {
        case "loadAnimation":
            applyLoadPayload(payload)
            renderAndPushLocked()
            return ["ok": true, "preset": preset.rawValue, "hasJson": document != nil]
        case "play":
            resumePlaybackLocked()
            return ["ok": true, "playing": true]
        case "pause":
            isPlaying = false
            return ["ok": true, "playing": false]
        case "seek":
            let raw = Double(payload["progress"] ?? "") ?? 0.0
            progress = min(1.0, max(0.0, raw))
            renderAndPushLocked()
            return ["ok": true, "progress": progress]
        case "setSpeed":
            let raw = Double(payload["speed"] ?? "") ?? 1.0
            speed = min(8.0, max(-8.0, raw))
            return ["ok": true, "speed": speed]
        case "burst":
            let posX = min(1.0, max(0.0, Double(payload["x"] ?? "") ?? 0.5))
            let posY = min(1.0, max(0.0, Double(payload["y"] ?? "") ?? 0.5))
            spawnBurstLocked(posX: posX, posY: posY)
            renderAndPushLocked()
            return ["ok": true]
        default:
            return nil
        }
    }

    private func resumePlaybackLocked() {
        if !loop && progress >= 0.999 && speed > 0.0 {
            progress = 0.0
        } else if !loop && progress <= 0.001 && speed < 0.0 {
            progress = 1.0
        }
        isPlaying = true
    }

    private func stopLocked() {
        isStopped = true
        renderTimer?.cancel()
        renderTimer = nil
        sink = nil
        pixelBufferPool = nil
        particles.removeAll()
        rings.removeAll()
    }

    private func applyLoadPayload(_ payload: [String: String]) {
        if let presetRaw = payload["preset"] {
            preset = LottiePreset.resolve(presetRaw)
        }
        if let json = payload["animationJson"] {
            let trimmed = json.trimmingCharacters(in: .whitespacesAndNewlines)
            document = trimmed.isEmpty ? nil : LottieJsonDocument.parse(trimmed)
        } else if payload["preset"] != nil {
            document = nil
        }
        if let loopRaw = payload["loop"] {
            loop = loopRaw != "false" && loopRaw != "0"
        }
        if let speedRaw = payload["speed"], let parsed = Double(speedRaw) {
            speed = min(8.0, max(-8.0, parsed))
        }
        if let autoRaw = payload["autoplay"] {
            isPlaying = autoRaw != "false" && autoRaw != "0"
        }
        progress = 0.0
    }

    private func startTimerLocked(fps: Int) {
        renderTimer?.cancel()
        let clampedFps = max(1, min(120, fps))
        let intervalNs = 1_000_000_000 / clampedFps
        let timer = DispatchSource.makeTimerSource(queue: renderQueue)
        timer.schedule(deadline: .now() + .nanoseconds(intervalNs), repeating: .nanoseconds(intervalNs))
        timer.setEventHandler { [weak self] in
            self?.tickLocked()
        }
        renderTimer = timer
        timer.resume()
    }

    private func tickLocked() {
        guard !isStopped else { return }
        let now = CACurrentMediaTime()
        let deltaSec = min(0.1, max(0.0, now - lastTickTime))
        lastTickTime = now
        advanceTimelineLocked(deltaSec: deltaSec)
        advanceBurstsLocked(deltaSec: deltaSec)
        renderAndPushLocked()
    }

    private func advanceTimelineLocked(deltaSec: Double) {
        guard isPlaying && !isScrubbing else { return }
        let duration = document?.durationSeconds ?? preset.durationSeconds
        var next = progress + (deltaSec * speed) / max(0.25, duration)
        if loop {
            next = next.truncatingRemainder(dividingBy: 1.0)
            if next < 0.0 { next += 1.0 }
        } else if next >= 1.0 {
            next = 1.0
            isPlaying = false
        } else if next <= 0.0 {
            next = 0.0
            isPlaying = false
        }
        progress = next
    }
}

private extension NativeLottieProducer {
    func advanceBurstsLocked(deltaSec: Double) {
        particles = particles.compactMap { item in
            var next = item
            next.age += deltaSec
            if next.age >= next.life { return nil }
            next.velY += 0.65 * deltaSec
            next.velX *= (1.0 - 0.8 * deltaSec)
            next.posX += next.velX * deltaSec
            next.posY += next.velY * deltaSec
            next.angle += next.spin * deltaSec
            return next
        }
        rings = rings.compactMap { ring in
            var next = ring
            next.age += deltaSec
            return next.age >= next.life ? nil : next
        }
    }

    func spawnBurstLocked(posX: Double, posY: Double) {
        burstSeed += 1
        let colors = LottiePresetRenderer.palette
        let ringColor = colors[burstSeed % colors.count]
        rings.append(InteractiveRing(posX: posX, posY: posY, age: 0.0, life: 0.75, color: ringColor))
        for idx in 0..<22 {
            let seed = Double(idx + burstSeed * 29)
            let angle = (Double(idx) / 22.0) * Double.pi * 2.0 + (LottiePresetRenderer.hash01(seed) - 0.5) * 0.25
            let vel = 0.22 + LottiePresetRenderer.hash01(seed * 3.1) * 0.48
            particles.append(InteractiveParticle(
                posX: posX,
                posY: posY,
                velX: cos(angle) * vel,
                velY: sin(angle) * vel - 0.12,
                size: 5.0 + LottiePresetRenderer.hash01(seed * 7.3) * 8.0,
                angle: LottiePresetRenderer.hash01(seed * 5.7) * Double.pi * 2.0,
                spin: (LottiePresetRenderer.hash01(seed * 11.1) - 0.5) * 14.0,
                color: colors[(idx + burstSeed) % colors.count],
                kind: idx % 3,
                age: 0.0,
                life: 0.7 + LottiePresetRenderer.hash01(seed * 2.3) * 0.55
            ))
        }
        if particles.count > 160 {
            particles.removeFirst(particles.count - 160)
        }
    }

    func renderAndPushLocked() {
        guard !isStopped, let cfg = config, let activeSink = sink else { return }
        let width = cfg.width
        let height = cfg.height
        let codedHeight = cfg.codedHeight

        guard let pixelBuffer = allocatePixelBufferLocked(width: width, height: codedHeight) else { return }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        memset(base, 0, bytesPerRow * codedHeight)

        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let context = CGContext(
            data: base,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return }

        let state = RenderSceneState(
            preset: preset,
            document: document,
            progress: progress,
            stackedAlpha: cfg.stackedAlpha,
            particles: particles,
            rings: rings
        )
        renderer.render(in: context, width: width, height: height, state: state)

        if cfg.stackedAlpha {
            packStackedAlpha(base: base, width: width, height: height, bytesPerRow: bytesPerRow)
        }

        activeSink.pushPixelBuffer(pixelBuffer, presentationTimeMs: CACurrentMediaTime() * 1000.0)
    }

    func packStackedAlpha(base: UnsafeMutableRawPointer, width: Int, height: Int, bytesPerRow: Int) {
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        for row in 0..<height {
            let srcRow = bytes + row * bytesPerRow
            let dstRow = bytes + (row + height) * bytesPerRow
            for col in 0..<width {
                let offset = col * 4
                let alpha = srcRow[offset + 3]
                if alpha > 0 && alpha < 255 {
                    let inv = 255.0 / Double(alpha)
                    srcRow[offset] = UInt8(min(255, Int(Double(srcRow[offset]) * inv)))
                    srcRow[offset + 1] = UInt8(min(255, Int(Double(srcRow[offset + 1]) * inv)))
                    srcRow[offset + 2] = UInt8(min(255, Int(Double(srcRow[offset + 2]) * inv)))
                }
                srcRow[offset + 3] = 255
                dstRow[offset] = alpha
                dstRow[offset + 1] = alpha
                dstRow[offset + 2] = alpha
                dstRow[offset + 3] = 255
            }
        }
    }

    func allocatePixelBufferLocked(width: Int, height: Int) -> CVPixelBuffer? {
        if pixelBufferPool == nil || poolWidth != width || poolHeight != height {
            let attrs: [CFString: Any] = [
                kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey: width,
                kCVPixelBufferHeightKey: height,
                kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary
            ]
            var pool: CVPixelBufferPool?
            let status = CVPixelBufferPoolCreate(kCFAllocatorDefault, nil, attrs as CFDictionary, &pool)
            guard status == kCVReturnSuccess else { return nil }
            pixelBufferPool = pool
            poolWidth = width
            poolHeight = height
        }
        guard let pool = pixelBufferPool else { return nil }
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
        return status == kCVReturnSuccess ? pixelBuffer : nil
    }
}
