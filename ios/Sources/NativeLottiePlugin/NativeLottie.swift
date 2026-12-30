import Foundation

public enum LottiePreset: String, CaseIterable, Sendable {
    case confettiBurst = "confetti-burst"
    case pulseLoader = "pulse-loader"
    case successCheck = "success-check"
    case orbitalRings = "orbital-rings"
    case waveformEq = "waveform-eq"

    public var durationSeconds: Double {
        switch self {
        case .confettiBurst:
            return 2.6
        case .pulseLoader:
            return 2.0
        case .successCheck:
            return 2.2
        case .orbitalRings:
            return 3.6
        case .waveformEq:
            return 2.4
        }
    }

    public static func resolve(_ rawValue: String?) -> LottiePreset {
        guard let value = rawValue, let preset = LottiePreset(rawValue: value) else {
            return .confettiBurst
        }
        return preset
    }
}

@objc public class NativeLottie: NSObject {
    public static let pluginVersion = "9.0.0"

    @objc public func getPluginVersion() -> String {
        return Self.pluginVersion
    }
}
