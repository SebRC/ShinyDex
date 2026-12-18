import Foundation

struct GetUnownChallengesQuery {}

final class GetUnownChallengesHandler {
    private let reader: UnownChallengeReader

    init(reader: UnownChallengeReader) {
        self.reader = reader
    }

    func handle(_ query: GetUnownChallengesQuery) -> UnownChallengeOverview {
        return UnownChallengeOverview(challenges: reader.readAll())
    }
}

struct GetUnownChallengeQuery {
    let challengeId: UnownChallengeID
}

final class GetUnownChallengeHandler {
    private let reader: UnownChallengeReader

    init(reader: UnownChallengeReader) {
        self.reader = reader
    }

    func handle(_ query: GetUnownChallengeQuery) -> UnownChallengeDetails? {
        return reader.readAll().first { $0.id == query.challengeId }
    }
}
