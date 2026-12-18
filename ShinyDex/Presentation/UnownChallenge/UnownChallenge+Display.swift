import UIKit

extension UnownLetter {
    fileprivate static let unownName = "Unown"

    var title: String {
        return "Unown \(symbol)"
    }

    var image: UIImage? {
        return PokemonSprites.makeImage(pokemonName: UnownLetter.unownName, formId: formId)
    }

    var spriteAssetName: String {
        return PokemonSprites.makeAssetName(pokemonName: UnownLetter.unownName, formId: formId)
    }

    var symbolName: String {
        switch self {
        case .letter(let letter): return "\(letter.lowercased()).square.fill"
        case .exclamation: return "exclamationmark.square.fill"
        case .question: return "questionmark.square.fill"
        }
    }

    var targetRule: String {
        return allowsAnyPokemon ? "\(symbol) isn't a letter, so you can hunt any Pokémon" : "Hunt a Pokémon beginning with \(symbol)"
    }

    var candidatesTitle: String {
        return allowsAnyPokemon ? "Any Pokémon" : "Beginning with \(symbol)"
    }
}

extension UnownChallengeDetails {
    fileprivate var targetChoice: String {
        guard let letter = letter, let target = target else { return "" }
        return letter.allowsAnyPokemon ? "Your pick is \(target.pokemonName)" : "\(letter.symbol) is for \(target.pokemonName)"
    }

    var progressText: String {
        switch stage {
        case .huntingUnown: return "Hunting a shiny Unown"
        case .choosingTarget: return "\(letter?.title ?? "") · Choose a Pokémon"
        case .huntingTarget, .complete: return targetChoice
        }
    }

    var detailText: String {
        guard isComplete else { return "Started \(createdDate.formatted(date: .abbreviated, time: .omitted))" }
        return [target?.linkedCatch?.formattedCaughtDate, totalEncounters.formattedEncounters].compactMap { $0 }.joined(separator: " · ")
    }

    var headline: String {
        switch stage {
        case .huntingUnown: return "Find a shiny Unown"
        case .choosingTarget: return "You got \(letter?.symbol ?? "")"
        case .huntingTarget: return targetChoice
        case .complete: return "Challenge complete"
        }
    }

    var explanation: String {
        switch stage {
        case .huntingUnown: return "Its letter decides what you hunt next"
        case .choosingTarget: return letter?.targetRule ?? ""
        case .huntingTarget: return "Find it shiny to finish the challenge"
        case .complete: return "\(targetChoice) · \(totalEncounters.formattedEncounters)"
        }
    }

    var image: UIImage? {
        guard isComplete, let caught = target?.linkedCatch else { return letter?.image ?? UnownLetter.question.image }
        return caught.spriteImage
    }
}

extension UnownChallengeOverview {
    var symbolName: String {
        let newest = inProgress.first ?? completed.first
        return (newest?.letter ?? .question).symbolName
    }

    var summaryText: String? {
        guard !isEmpty else { return nil }
        let progress = inProgress.count == 1 ? inProgress.first?.progressText : "\(inProgress.count.grouped) in progress"
        return [inProgress.isEmpty ? nil : progress, completed.isEmpty ? nil : "\(completed.count.grouped) complete"].compactMap { $0 }.joined(separator: " · ")
    }
}

extension Int {
    var formattedEncounters: String {
        return self == 1 ? "1 encounter" : "\(grouped) encounters"
    }
}
