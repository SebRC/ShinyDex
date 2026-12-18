import Foundation

protocol UnownChallengeRepository {
    func getAll() -> [UnownChallenge]
    func save(_ challenge: UnownChallenge)
    func delete(id: UUID)
}

extension UnownChallengeRepository {
    func find(id: UUID) -> UnownChallenge? {
        return getAll().first { $0.id == id }
    }
}
