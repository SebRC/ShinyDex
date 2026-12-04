import UIKit

extension GameLanguage {
    var title: String {
        switch self {
        case .japanese: return "Japanese"
        case .english: return "English"
        case .french: return "French"
        case .italian: return "Italian"
        case .german: return "German"
        case .spanish: return "Spanish"
        case .korean: return "Korean"
        }
    }
}

extension Games {
    var coverImage: UIImage? {
        return GamesList.games[self].flatMap { PixelArt.makeCenteredImage(named: $0.coverPokemon) }
    }

    var hasOverworldSprites: Bool {
        return (3...4).contains(GamesList.games[self]?.generation ?? 0)
    }
}

extension SaveFileSummary {
    static func formatTrainerId(_ trainerId: Int) -> String {
        return String(format: "%05d", trainerId)
    }

    var title: String {
        return label == game.rawValue ? game.displayName : label
    }

    var trainerLine: String? {
        let parts = [trainerName.map { "OT \($0)" }, trainerId.map { "ID \(SaveFileSummary.formatTrainerId($0))" }, language?.title].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var livingText: String {
        return livingCount == 1 ? "1 shiny" : "\(livingCount) shinies"
    }

    var titleWithGame: String {
        return title == game.displayName ? title : "\(title) (\(game.displayName))"
    }
}
