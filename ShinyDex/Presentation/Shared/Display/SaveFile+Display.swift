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

extension TrainerGender {
    var title: String {
        switch self {
        case .boy: return "Boy"
        case .girl: return "Girl"
        }
    }
}

extension Games {
    var coverImage: UIImage? {
        return GamesList.games[self].flatMap { PixelArt.makeCenteredImage(named: $0.coverPokemon) }
    }

    static let iconSide: CGFloat = 56
    static let gridIconSide: CGFloat = 64

    var homeMenuIconName: String {
        let slug = rawValue.lowercased().replacingOccurrences(of: " ", with: "-").filter { $0.isLetter || $0.isNumber || $0 == "-" }
        return slug + "-home-icon"
    }

    var icon: UIImage? {
        return makeIcon(side: Games.iconSide)
    }

    func makeIcon(side: CGFloat) -> UIImage? {
        return PixelArt.makeCrispImage(named: homeMenuIconName, side: side) ?? coverImage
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
        let parts = [trainerName.map { "OT \($0)" }, trainerGender?.title, trainerId.map { "ID \(SaveFileSummary.formatTrainerId($0))" }, language?.title].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var livingText: String {
        return livingCount == 1 ? "1 shiny" : "\(livingCount) shinies"
    }

    var titleWithGame: String {
        return title == game.displayName ? title : "\(title) (\(game.displayName))"
    }
}
