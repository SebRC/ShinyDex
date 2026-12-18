import Foundation

struct GetLinkableUnownChallengeCatchesQuery {
    let challengeId: UnownChallengeID
    let step: UnownChallengeStep
}

final class GetLinkableUnownChallengeCatchesHandler {
    private let reader: UnownChallengeReader

    init(reader: UnownChallengeReader) {
        self.reader = reader
    }

    func handle(_ query: GetLinkableUnownChallengeCatchesQuery) -> [CatchSummary] {
        return reader.findLinkableCatches(for: query.step, challengeId: query.challengeId)
    }
}
