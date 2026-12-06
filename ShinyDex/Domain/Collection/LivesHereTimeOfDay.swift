import Foundation

enum LivesHereTimeOfDay: String, CaseIterable {
    case auto
    case dawn
    case day
    case dusk
    case night

    static let dawnHours = 5..<8
    static let dayHours = 8..<17
    static let duskHours = 17..<20

    func resolve(atHour hour: Int) -> LivesHereTimeOfDay {
        guard self == .auto else { return self }
        if Self.dawnHours.contains(hour) {
            return .dawn
        }
        if Self.dayHours.contains(hour) {
            return .day
        }
        if Self.duskHours.contains(hour) {
            return .dusk
        }
        return .night
    }
}
