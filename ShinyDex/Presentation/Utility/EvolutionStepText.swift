import Foundation

enum EvolutionStepText {
    static func makeLabel(for step: EvolutionStep?) -> String {
        guard let step = step else { return "Evolves" }
        let method: String
        switch step.kind {
        case .level:
            method = step.level.map { "Lv. \($0)" } ?? "Level up"
        case .item:
            method = step.itemName ?? "Use an item"
        case .heldItem:
            method = step.itemName.map { "Hold \($0)" } ?? "Hold an item"
        case .friendship:
            method = "Friendship"
        case .trade:
            method = step.itemName.map { "Trade holding \($0)" } ?? "Trade"
        case .other:
            method = step.detail.map(capitalizeFirstLetter) ?? "Special"
        }
        return [method, step.timeOfDay.map(formatTimeOfDay)].compactMap { $0 }.joined(separator: " ")
    }

    static func makeAccessibilityLabel(for step: EvolutionStep?) -> String {
        guard let step = step, step.kind != .other, let detail = step.detail else { return makeLabel(for: step) }
        return "\(makeLabel(for: step)), \(detail)"
    }

    private static func formatTimeOfDay(_ timeOfDay: String) -> String {
        switch timeOfDay {
        case "day": return "by day"
        case "night": return "at night"
        default: return "at \(timeOfDay)"
        }
    }

    private static func capitalizeFirstLetter(_ text: String) -> String {
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}
