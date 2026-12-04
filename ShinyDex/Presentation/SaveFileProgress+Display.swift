import UIKit

extension MilestoneSection {
    var title: String {
        switch self {
        case .badges: return "Badges"
        case .trials: return "Trials"
        case .nobles: return "Nobles"
        case .league: return "League"
        case .pokedex: return "Pokédex"
        case .legendaries: return "Legendaries"
        case .trainerCard: return "Trainer card"
        }
    }
}

extension SaveFileProgress {
    static func formatStars(earned: Int, total: Int) -> String {
        return String(repeating: "★", count: earned) + String(repeating: "☆", count: max(total - earned, 0))
    }

    static func formatCount(_ completed: Int, of total: Int) -> String {
        return "\(completed) of \(total)"
    }

    var starsText: String {
        return SaveFileProgress.formatStars(earned: earnedStars, total: stars.count)
    }

    var spokenStars: String {
        return "\(earnedStars) of \(stars.count) stars"
    }
}

extension SaveFileProgress.Section {
    var countText: String {
        return "\(completedCount)/\(items.count)"
    }

    var nextItem: SaveFileProgress.Item? {
        return items.first { !$0.isCompleted }
    }
}

extension SaveFileProgress.Item {
    static let badgeSide: CGFloat = 40

    func makeBadgeImage() -> UIImage? {
        guard let imageName = imageName, let badge = UIImage(named: imageName) else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: SaveFileProgress.Item.badgeSide, height: SaveFileProgress.Item.badgeSide)
        let format = UIGraphicsImageRendererFormat.default()
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: bounds.size, format: format).image { context in
            badge.draw(in: bounds)
            guard !isCompleted else { return }
            UIColor.gray.setFill()
            context.fill(bounds, blendMode: .saturation)
            badge.draw(in: bounds, blendMode: .destinationIn, alpha: 0.6)
        }
    }

    var subtitle: String? {
        let date = completedDate.map { DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .none) }
        let parts = [detail, date].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
