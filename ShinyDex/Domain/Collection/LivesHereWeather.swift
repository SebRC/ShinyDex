import Foundation

enum LivesHereWeather: String, CaseIterable {
    case auto
    case clear
    case sunshine
    case rain
    case snow
    case leaves
    case fireflies
    case ash
    case sandstorm
    case fog

    func resolve(on ground: LivesHereGround, at time: LivesHereTimeOfDay) -> LivesHereWeather {
        guard self == .auto else { return self }
        switch ground {
        case .snow: return .snow
        case .volcanicAsh: return .ash
        case .forestFloor: return .leaves
        case .meadow: return time == .night ? .fireflies : .clear
        case .sand: return time == .day ? .sunshine : .clear
        case .desert: return .sandstorm
        case .caveFloor: return .fog
        case .plains, .paving: return .clear
        }
    }

    var slowsWalking: Bool {
        switch self {
        case .rain, .snow, .ash, .sandstorm: return true
        case .auto, .clear, .sunshine, .leaves, .fireflies, .fog: return false
        }
    }
}
