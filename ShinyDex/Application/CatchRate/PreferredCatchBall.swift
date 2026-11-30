import Foundation

enum CatchRateKeys {
    static let preferredBall = "catchRatePreferredBall"
}

struct GetPreferredCatchBallQuery {}

final class GetPreferredCatchBallHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ query: GetPreferredCatchBallQuery) -> String? {
        return keyValueStore.getString(forKey: CatchRateKeys.preferredBall)
    }
}

struct SavePreferredCatchBallCommand {
    let ball: String?
}

final class SavePreferredCatchBallHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: SavePreferredCatchBallCommand) {
        keyValueStore.setString(command.ball, forKey: CatchRateKeys.preferredBall)
    }
}
