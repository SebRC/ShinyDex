import Foundation

enum UnownLetter: Hashable {
    case letter(Character)
    case exclamation
    case question

    static let unownNumber = 200
    static let all = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(UnownLetter.letter) + [.exclamation, .question]

    fileprivate static let standardFormLetter = UnownLetter.letter("A")

    init?(id: String) {
        guard let match = UnownLetter.all.first(where: { $0.id == id }) else { return nil }
        self = match
    }

    init?(formId: String?) {
        guard let formId = formId else {
            self = UnownLetter.standardFormLetter
            return
        }
        self.init(id: formId)
    }

    var id: String {
        switch self {
        case .letter(let character): return character.lowercased()
        case .exclamation: return "exclamation"
        case .question: return "question"
        }
    }

    var formId: String? {
        return self == UnownLetter.standardFormLetter ? nil : id
    }

    var symbol: String {
        switch self {
        case .letter(let character): return String(character)
        case .exclamation: return "!"
        case .question: return "?"
        }
    }

    var allowsAnyPokemon: Bool {
        return self == .exclamation || self == .question
    }

    func matches(_ pokemonName: String) -> Bool {
        guard case .letter(let character) = self else { return true }
        return pokemonName.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).first?.uppercased() == String(character)
    }
}
