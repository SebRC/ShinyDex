import Foundation

final class UserDefaultsStore: KeyValueStore {
    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func getBool(forKey key: String) -> Bool {
        return userDefaults.bool(forKey: key)
    }

    func set(_ value: Bool, forKey key: String) {
        userDefaults.set(value, forKey: key)
    }

    func getDate(forKey key: String) -> Date? {
        return userDefaults.object(forKey: key) as? Date
    }

    func set(_ date: Date?, forKey key: String) {
        userDefaults.set(date, forKey: key)
    }

    func getString(forKey key: String) -> String? {
        return userDefaults.string(forKey: key)
    }

    func setString(_ string: String?, forKey key: String) {
        userDefaults.set(string, forKey: key)
    }

    func getAllSettings() -> [String: SettingValue] {
        return userDefaults.dictionaryRepresentation().compactMapValues(UserDefaultsStore.makeSettingValue)
    }

    private static func makeSettingValue(from value: Any) -> SettingValue? {
        if let text = value as? String {
            return .text(text)
        }
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return .flag(number.boolValue)
    }
}
