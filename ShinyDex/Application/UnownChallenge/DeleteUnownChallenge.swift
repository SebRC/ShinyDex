import Foundation

struct DeleteUnownChallengeCommand {
    let challengeId: UnownChallengeID
}

final class DeleteUnownChallengeHandler {
    private let challengeRepository: UnownChallengeRepository

    init(challengeRepository: UnownChallengeRepository) {
        self.challengeRepository = challengeRepository
    }

    func handle(_ command: DeleteUnownChallengeCommand) {
        challengeRepository.delete(id: command.challengeId.rawValue)
    }
}
