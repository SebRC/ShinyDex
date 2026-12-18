import Foundation

struct BackedUpSettings: Codable, Equatable {
    private static let keyPrefixes = [
        "trainingPlan",
        "effortBattle",
        "catchPlayback",
        "journeyPlayback",
        "huntingScope",
        "huntSuggestions",
        "safariZonePlan",
        "catchRatePreferredBall",
        "achievementClaimed",
        "didClaimExistingAchievements"
    ]

    private(set) var flags = [String: Bool]()
    private(set) var texts = [String: String]()

    static func read(from keyValueStore: KeyValueStore) -> BackedUpSettings {
        var settings = BackedUpSettings()
        for (key, value) in keyValueStore.getAllSettings() where isBackedUp(key) {
            switch value {
            case .flag(let flag):
                settings.flags[key] = flag
            case .text(let text):
                settings.texts[key] = text
            }
        }
        return settings
    }

    func replaceSettings(in keyValueStore: KeyValueStore) {
        let current = BackedUpSettings.read(from: keyValueStore)
        current.flags.keys.filter { flags[$0] == nil }.forEach { keyValueStore.set(false, forKey: $0) }
        current.texts.keys.filter { texts[$0] == nil }.forEach { keyValueStore.setString(nil, forKey: $0) }
        flags.filter { BackedUpSettings.isBackedUp($0.key) }.forEach { keyValueStore.set($0.value, forKey: $0.key) }
        texts.filter { BackedUpSettings.isBackedUp($0.key) }.forEach { keyValueStore.setString($0.value, forKey: $0.key) }
    }

    private static func isBackedUp(_ key: String) -> Bool {
        return keyPrefixes.contains { key.hasPrefix($0) }
    }
}
