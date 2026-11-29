import Foundation

struct SaveJourneyPlaybackSettingsCommand {
    let journeyId: JourneyID
    let settings: JourneyPlaybackSettings
}

final class SaveJourneyPlaybackSettingsHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: SaveJourneyPlaybackSettingsCommand) {
        let id = command.journeyId
        let settings = command.settings
        keyValueStore.setString(settings.game?.rawValue, forKey: JourneyPlaybackKeys.makeGameKey(for: id))
        keyValueStore.setString(settings.scenery, forKey: JourneyPlaybackKeys.makeSceneryKey(for: id))
        keyValueStore.setString(settings.weather, forKey: JourneyPlaybackKeys.makeWeatherKey(for: id))
        keyValueStore.set(!settings.showsCrown, forKey: JourneyPlaybackKeys.makeHidesCrownKey(for: id))
        keyValueStore.set(!settings.includesPhases, forKey: JourneyPlaybackKeys.makeExcludesPhasesKey(for: id))
        keyValueStore.set(true, forKey: JourneyPlaybackKeys.hasChangedSettings)
    }
}
