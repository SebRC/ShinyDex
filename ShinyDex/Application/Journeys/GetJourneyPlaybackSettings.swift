import Foundation

struct GetJourneyPlaybackSettingsQuery {
    let journeyId: JourneyID
}

final class GetJourneyPlaybackSettingsHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ query: GetJourneyPlaybackSettingsQuery) -> JourneyPlaybackSettings {
        let id = query.journeyId
        return JourneyPlaybackSettings(game: keyValueStore.getString(forKey: JourneyPlaybackKeys.makeGameKey(for: id)).flatMap(Games.init(rawValue:)),
                                       scenery: keyValueStore.getString(forKey: JourneyPlaybackKeys.makeSceneryKey(for: id)),
                                       weather: keyValueStore.getString(forKey: JourneyPlaybackKeys.makeWeatherKey(for: id)),
                                       showsCrown: !keyValueStore.getBool(forKey: JourneyPlaybackKeys.makeHidesCrownKey(for: id)),
                                       includesPhases: !keyValueStore.getBool(forKey: JourneyPlaybackKeys.makeExcludesPhasesKey(for: id)))
    }
}
