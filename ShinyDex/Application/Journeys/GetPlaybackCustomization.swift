import Foundation

struct GetPlaybackCustomizationQuery {}

struct PlaybackCustomization: Equatable {
    let hasChangedSettings: Bool
}

final class GetPlaybackCustomizationHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ query: GetPlaybackCustomizationQuery) -> PlaybackCustomization {
        return PlaybackCustomization(hasChangedSettings: keyValueStore.getBool(forKey: JourneyPlaybackKeys.hasChangedSettings))
    }
}
