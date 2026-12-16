import Foundation

extension SaveFileProgress {
    static let trainerCardTitle = "Trainer card"

    var starsText: String {
        return String(repeating: "★", count: earnedStars) + String(repeating: "☆", count: max(stars.count - earnedStars, 0))
    }

    var spokenStars: String {
        return "\(earnedStars) of \(stars.count) stars"
    }

    var nextStar: Item? {
        return stars.first { !$0.isCompleted }
    }
}

extension SaveFileProgress.Item {
    var subtitle: String? {
        let date = isCompleted ? completedDate.map { DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .none) } ?? "No date" : nil
        let parts = [detail, date].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
