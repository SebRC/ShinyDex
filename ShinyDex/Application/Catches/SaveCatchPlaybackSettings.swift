import Foundation

struct SaveCatchPlaybackSettingsCommand {
    let catchId: CatchID
    let settings: CatchPlaybackSettings
}

final class SaveCatchPlaybackSettingsHandler {
    private let catchRepository: CatchRepository
    private let keyValueStore: KeyValueStore

    init(catchRepository: CatchRepository, keyValueStore: KeyValueStore) {
        self.catchRepository = catchRepository
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: SaveCatchPlaybackSettingsCommand) {
        keyValueStore.setString(command.settings.weather, forKey: CatchPlaybackKeys.weather)
        keyValueStore.set(!command.settings.includesPhases, forKey: CatchPlaybackKeys.excludesPhases)
        keyValueStore.setString(command.settings.encounterArea, forKey: CatchPlaybackKeys.makeEncounterAreaKey(for: command.catchId))
        keyValueStore.setString(command.settings.technique, forKey: CatchPlaybackKeys.makeTechniqueKey(for: command.catchId))
        if let caught = catchRepository.get(id: command.catchId.rawValue) {
            keyValueStore.setString(command.settings.style, forKey: CatchPlaybackKeys.makeStyleKey(for: caught.number))
            keyValueStore.setString(command.settings.scenery, forKey: CatchPlaybackKeys.makeSceneryKey(for: caught.number))
        }
    }
}
