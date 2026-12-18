import Foundation

enum SettingValue: Equatable {
    case flag(Bool)
    case text(String)
}

protocol KeyValueStore {
    func getBool(forKey key: String) -> Bool
    func set(_ value: Bool, forKey key: String)
    func getDate(forKey key: String) -> Date?
    func set(_ date: Date?, forKey key: String)
    func getString(forKey key: String) -> String?
    func setString(_ string: String?, forKey key: String)
    func getAllSettings() -> [String: SettingValue]
}
