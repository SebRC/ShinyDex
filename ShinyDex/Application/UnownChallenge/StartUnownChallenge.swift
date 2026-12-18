import Foundation

struct StartUnownChallengeCommand {}

final class StartUnownChallengeHandler {
    private let challengeRepository: UnownChallengeRepository
    private let makeCurrentDate: () -> Date

    init(challengeRepository: UnownChallengeRepository, makeCurrentDate: @escaping () -> Date = Date.init) {
        self.challengeRepository = challengeRepository
        self.makeCurrentDate = makeCurrentDate
    }

    @discardableResult
    func handle(_ command: StartUnownChallengeCommand) -> UnownChallengeID {
        let challenge = UnownChallenge(createdDate: makeCurrentDate())
        challengeRepository.save(challenge)
        return UnownChallengeID(rawValue: challenge.id)
    }
}
