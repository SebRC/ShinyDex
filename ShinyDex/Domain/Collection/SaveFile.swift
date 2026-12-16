import Foundation

enum GameLanguage: String, CaseIterable {
    case japanese = "JPN"
    case english = "ENG"
    case french = "FRE"
    case italian = "ITA"
    case german = "GER"
    case spanish = "SPA"
    case korean = "KOR"
}

enum TrainerGender: String, CaseIterable {
    case boy
    case girl
}

extension Games {
    var trainerGenders: [TrainerGender] {
        switch self {
        case .Red, .Blue, .Yellow, .Gold, .Silver: return [.boy]
        default: return TrainerGender.allCases
        }
    }
}

struct SaveFile: Equatable {
    static let trainerIdRange = 0...65535
    static let maximumTrainerNameLength = 7
    static let maximumLabelLength = 30

    let id: UUID
    let game: Games
    var label: String
    var trainerName: String?
    var trainerId: Int?
    var language: GameLanguage?
    var trainerGender: TrainerGender?
    var journeyIds: [UUID]
    var isFavourite: Bool
    var completedMilestones: [String: Date]
    var undatedMilestoneIds: Set<String>
    var ground: LivesHereGround
    var weather: LivesHereWeather
    var timeOfDay: LivesHereTimeOfDay
    let createdDate: Date

    init(id: UUID = UUID(), game: Games, label: String? = nil, trainerName: String? = nil, trainerId: Int? = nil, language: GameLanguage? = nil,
         trainerGender: TrainerGender? = nil, journeyIds: [UUID] = [], isFavourite: Bool = false, completedMilestones: [String: Date] = [:], undatedMilestoneIds: Set<String> = [], ground: LivesHereGround = .plains, weather: LivesHereWeather = .auto,
         timeOfDay: LivesHereTimeOfDay = .auto,
         createdDate: Date = Date()) {
        self.id = id
        self.game = game
        self.label = SaveFile.normalizeLabel(label, for: game)
        self.trainerName = SaveFile.normalizeTrainerName(trainerName)
        self.trainerId = SaveFile.normalizeTrainerId(trainerId)
        self.language = language
        self.trainerGender = trainerGender.flatMap { game.trainerGenders.contains($0) ? $0 : nil }
        self.journeyIds = SaveFile.normalizeJourneyIds(journeyIds)
        self.isFavourite = isFavourite
        self.completedMilestones = completedMilestones
        self.undatedMilestoneIds = undatedMilestoneIds.subtracting(completedMilestones.keys)
        self.ground = ground
        self.weather = weather
        self.timeOfDay = timeOfDay
        self.createdDate = createdDate
    }

    var completedMilestoneIds: Set<String> {
        return Set(completedMilestones.keys).union(undatedMilestoneIds)
    }

    mutating func completeMilestone(_ id: String, on date: Date?) {
        completedMilestones[id] = date
        if date == nil {
            undatedMilestoneIds.insert(id)
        }
        else {
            undatedMilestoneIds.remove(id)
        }
    }

    mutating func removeMilestone(_ id: String) {
        completedMilestones[id] = nil
        undatedMilestoneIds.remove(id)
    }

    static func normalizeLabel(_ label: String?, for game: Games) -> String {
        let trimmed = (label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? game.rawValue : String(trimmed.prefix(maximumLabelLength))
    }

    static func normalizeTrainerName(_ name: String?) -> String? {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(maximumTrainerNameLength))
    }

    static func normalizeTrainerId(_ trainerId: Int?) -> Int? {
        guard let trainerId = trainerId, trainerIdRange.contains(trainerId) else { return nil }
        return trainerId
    }

    static func normalizeJourneyIds(_ ids: [UUID]) -> [UUID] {
        var unique = [UUID]()
        for id in ids where !unique.contains(id) {
            unique.append(id)
        }
        return unique
    }

    static func encodeJourneyIds(_ ids: [UUID]) -> String {
        return ids.map { $0.uuidString }.joined(separator: ",")
    }

    static func decodeJourneyIds(_ text: String?) -> [UUID] {
        return (text ?? "").split(separator: ",").compactMap { UUID(uuidString: String($0)) }
    }

    static func encodeCompletedMilestones(_ milestones: [String: Date], undatedIds: Set<String> = []) -> String? {
        guard !milestones.isEmpty || !undatedIds.isEmpty else { return nil }
        var secondsById: [String: Any] = milestones.mapValues { $0.timeIntervalSince1970 }
        undatedIds.subtracting(milestones.keys).forEach { secondsById[$0] = NSNull() }
        return (try? JSONSerialization.data(withJSONObject: secondsById, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func decodeCompletedMilestones(_ text: String?) -> [String: Date] {
        return decodeMilestoneSeconds(text).compactMapValues { ($0 as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) } }
    }

    static func decodeUndatedMilestoneIds(_ text: String?) -> Set<String> {
        return Set(decodeMilestoneSeconds(text).filter { $0.value is NSNull }.keys)
    }

    private static func decodeMilestoneSeconds(_ text: String?) -> [String: Any] {
        guard let data = text?.data(using: .utf8) else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }
}
