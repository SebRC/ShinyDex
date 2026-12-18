import Foundation

struct UpdateUnownChallengeCommand {
    enum Change: Equatable {
        case linkUnown(CatchID, letter: UnownLetter)
        case setLetter(UnownLetter)
        case resetUnown
        case chooseTarget(number: Int)
        case linkTarget(CatchID?)
    }

    let challengeId: UnownChallengeID
    let change: Change
}

final class UpdateUnownChallengeHandler {
    private let challengeRepository: UnownChallengeRepository
    private let updateCatch: UpdateCatchHandler

    init(challengeRepository: UnownChallengeRepository, updateCatch: UpdateCatchHandler) {
        self.challengeRepository = challengeRepository
        self.updateCatch = updateCatch
    }

    func handle(_ command: UpdateUnownChallengeCommand) throws {
        guard var challenge = challengeRepository.find(id: command.challengeId.rawValue) else { return }
        switch command.change {
        case .linkUnown(let catchId, let letter):
            try recordLetter(letter, on: catchId)
            challenge.linkUnown(catchId.rawValue, letter: letter)
        case .setLetter(let letter):
            if let catchId = challenge.unownCatchId.map(CatchID.init(rawValue:)) {
                try recordLetterIfCaught(letter, on: catchId)
            }
            challenge.recordLetter(letter)
        case .resetUnown:
            challenge.resetUnown()
        case .chooseTarget(let number):
            challenge.chooseTarget(number)
        case .linkTarget(let catchId):
            challenge.linkTarget(catchId?.rawValue)
        }
        challengeRepository.save(challenge)
    }

    private func recordLetterIfCaught(_ letter: UnownLetter, on catchId: CatchID) throws {
        do {
            try recordLetter(letter, on: catchId)
        }
        catch CatchUpdateError.notFound {
            return
        }
    }

    private func recordLetter(_ letter: UnownLetter, on catchId: CatchID) throws {
        try updateCatch.handle(UpdateCatchCommand(catchId: catchId, change: .form(letter.formId)))
    }
}
