import Capacitor
#if canImport(CapgoNativeSurfaceCore)
import CapgoNativeSurfaceCore
#elseif canImport(CapgoCapacitorNativeSurface)
import CapgoCapacitorNativeSurface
#endif
#if canImport(CapacitorNativeSurfacePlugin)
import CapacitorNativeSurfacePlugin
#endif
import Foundation

@objc(NativeLottiePlugin)
public class NativeLottiePlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "NativeLottiePlugin"
    public let jsName = "NativeLottie"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getPluginVersion", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "loadAnimation", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "play", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "pause", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "seek", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setSpeed", returnType: CAPPluginReturnPromise)
    ]

    private let implementation = NativeLottie()

    override public func load() {
        super.load()
        // Apps never install Native Surface: register its bridge when the app does not list it.
        CapacitorNativeSurfacePlugin.ensureRegistered(on: bridge)
        NativeSurfaceRegistry.shared.registerProducer(type: "native-lottie") {
            NativeLottieProducer()
        }
    }

    @objc func getPluginVersion(_ call: CAPPluginCall) {
        call.resolve([
            "version": implementation.getPluginVersion()
        ])
    }

    @objc func loadAnimation(_ call: CAPPluginCall) {
        guard let surfaceId = call.getString("surfaceId"), !surfaceId.isEmpty else {
            call.reject("surfaceId is required")
            return
        }
        var payload: [String: String] = [:]
        if let preset = call.getString("preset") {
            payload["preset"] = preset
        }
        if let animationJson = call.getString("animationJson") {
            payload["animationJson"] = animationJson
        }
        if let loop = call.getBool("loop") {
            payload["loop"] = loop ? "true" : "false"
        }
        if let speed = call.getDouble("speed") {
            payload["speed"] = "\(speed)"
        }
        if let autoplay = call.getBool("autoplay") {
            payload["autoplay"] = autoplay ? "true" : "false"
        }
        sendSurfaceCommand(call, surfaceId: surfaceId, command: "loadAnimation", payload: payload)
    }

    @objc func play(_ call: CAPPluginCall) {
        guard let surfaceId = call.getString("surfaceId"), !surfaceId.isEmpty else {
            call.reject("surfaceId is required")
            return
        }
        sendSurfaceCommand(call, surfaceId: surfaceId, command: "play", payload: [:])
    }

    @objc func pause(_ call: CAPPluginCall) {
        guard let surfaceId = call.getString("surfaceId"), !surfaceId.isEmpty else {
            call.reject("surfaceId is required")
            return
        }
        sendSurfaceCommand(call, surfaceId: surfaceId, command: "pause", payload: [:])
    }

    @objc func seek(_ call: CAPPluginCall) {
        guard let surfaceId = call.getString("surfaceId"), !surfaceId.isEmpty else {
            call.reject("surfaceId is required")
            return
        }
        let progress = min(1.0, max(0.0, call.getDouble("progress") ?? 0.0))
        sendSurfaceCommand(call, surfaceId: surfaceId, command: "seek", payload: ["progress": "\(progress)"])
    }

    @objc func setSpeed(_ call: CAPPluginCall) {
        guard let surfaceId = call.getString("surfaceId"), !surfaceId.isEmpty else {
            call.reject("surfaceId is required")
            return
        }
        let speed = min(8.0, max(-8.0, call.getDouble("speed") ?? 1.0))
        sendSurfaceCommand(call, surfaceId: surfaceId, command: "setSpeed", payload: ["speed": "\(speed)"])
    }

    private func sendSurfaceCommand(
        _ call: CAPPluginCall,
        surfaceId: String,
        command: String,
        payload: [String: String]
    ) {
        do {
            _ = try NativeSurfaceManager.shared.sendCommand(
                surfaceId: surfaceId,
                command: command,
                payload: payload
            )
            call.resolve()
        } catch {
            call.reject("Failed to execute '\(command)' on '\(surfaceId)': \(error.localizedDescription)")
        }
    }
}
