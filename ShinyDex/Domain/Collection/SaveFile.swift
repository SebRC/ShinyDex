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
    var journeyIds: [UUID]
    var isFavourite: Bool
    var completedMilestones: [String: Date]
    var ground: LivesHereGround
    var weather: LivesHereWeather
    var timeOfDay: LivesHereTimeOfDay
    let createdDate: Date

    init(id: UUID = UUID(), game: Games, label: String? = nil, trainerName: String? = nil, trainerId: Int? = nil, language: GameLanguage? = nil,
         journeyIds: [UUID] = [], isFavourite: Bool = false, completedMilestones: [String: Date] = [:], ground: LivesHereGround = .plains, weather: LivesHereWeather = .auto,
         timeOfDay: LivesHereTimeOfDay = .auto,
         createdDate: Date = Date()) {
        self.id = id
        self.game = game
        self.label = SaveFile.normalizeLabel(label, for: game)
        self.trainerName = SaveFile.normalizeTrainerName(trainerName)
        self.trainerId = SaveFile.normalizeTrainerId(trainerId)
        self.language = language
        self.journeyIds = SaveFile.normalizeJourneyIds(journeyIds)
        self.isFavourite = isFavourite
        self.completedMilestones = completedMilestones
        self.ground = ground
        self.weather = weather
        self.timeOfDay = timeOfDay
        self.createdDate = createdDate
    }

    var completedMilestoneIds: Set<String> {
        return Set(completedMilestones.keys)
    }

    mutating func setMilestone(_ id: String, isCompleted: Bool, on date: Date) {
        if isCompleted {
            completedMilestones[id] = completedMilestones[id] ?? date
        }
        else {
            completedMilestones[id] = nil
        }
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

    static func encodeCompletedMilestones(_ milestones: [String: Date]) -> String? {
        guard !milestones.isEmpty else { return nil }
        let secondsById = milestones.mapValues { $0.timeIntervalSince1970 }
        return (try? JSONSerialization.data(withJSONObject: secondsById, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func decodeCompletedMilestones(_ text: String?) -> [String: Date] {
        guard let data = text?.data(using: .utf8),
              let secondsById = (try? JSONSerialization.jsonObject(with: data)) as? [String: Double] else { return [:] }
        return secondsById.mapValues { Date(timeIntervalSince1970: $0) }
    }
}
