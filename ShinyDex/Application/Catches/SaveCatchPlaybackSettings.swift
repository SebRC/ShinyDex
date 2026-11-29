import Foundation

struct SaveCatchPlaybackSettingsCommand {
    let settings: CatchPlaybackSettings
}

final class SaveCatchPlaybackSettingsHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: SaveCatchPlaybackSettingsCommand) {
        keyValueStore.setString(command.settings.scenery, forKey: CatchPlaybackKeys.scenery)
        keyValueStore.setString(command.settings.weather, forKey: CatchPlaybackKeys.weather)
        keyValueStore.set(!command.settings.includesPhases, forKey: CatchPlaybackKeys.excludesPhases)
        keyValueStore.setString(command.settings.style, forKey: CatchPlaybackKeys.style)
    }
}
