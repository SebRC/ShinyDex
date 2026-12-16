import Foundation

struct JourneyMember: Equatable {
    let number: Int
    let name: String
    let isCaught: Bool
}

struct JourneySummary: Equatable {
    let id: JourneyID
    let name: String
    let caughtCount: Int
    let members: [JourneyMember]
    var game: Games? = nil

    var isComplete: Bool {
        return !members.isEmpty && caughtCount == members.count
    }
}

struct JourneyEntryDetails: Equatable {
    let id: JourneyEntryID
    let number: Int
    let pokemonName: String?
    let linkedCatch: CatchSummary?
    let linkableCatchCount: Int
    let phases: [CatchSummary]
    let formId: String?
    let formName: String?
    var suggestion: HuntSuggestionSummary? = nil
    var missingFromGame: Games? = nil
}

struct JourneyTimelineStep: Equatable {
    let caught: CatchSummary
    let isPhase: Bool
    let entryPokemonName: String?
    var alsoPhaseWhileHunting: String? = nil
}

struct JourneyDetails: Equatable {
    let id: JourneyID
    let name: String
    let entries: [JourneyEntryDetails]
    let timeline: [JourneyTimelineStep]
    var tally = JourneyTally(catches: [])
    var game: Games? = nil

    var caughtCount: Int {
        return entries.filter { $0.linkedCatch != nil }.count
    }

    var phaseCount: Int {
        return entries.reduce(0) { $0 + $1.phases.count }
    }
}

enum JourneyCatchRole {
    case target, phase
}

struct JourneyCatchLinks {
    let catches: [Catch]
    let catchesById: [UUID: Catch]
    let evolutions: Evolutions

    init(catches: [Catch], evolutions: Evolutions) {
        self.catches = catches
        catchesById = Dictionary(catches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.evolutions = evolutions
    }

    func findLinkableCatches(for entry: JourneyEntry, in journey: Journey, as role: JourneyCatchRole = .target) -> [Catch] {
        switch role {
        case .target:
            let line = Set(evolutions.getLine(of: entry.number)).union([entry.number])
            return catches
                .filter { !$0.isFailed && line.contains($0.number) && $0.matchesForm(entry.formId) && journey.canLink($0.id, to: entry.id) }
                .sorted { ($0.number == entry.number ? 0 : 1, $0.caughtDate ?? .distantPast) < ($1.number == entry.number ? 0 : 1, $1.caughtDate ?? .distantPast) }
        case .phase:
            return catches
                .filter { journey.canAddPhase($0.id, to: entry.id) }
                .sorted { ($0.caughtDate ?? .distantPast) > ($1.caughtDate ?? .distantPast) }
        }
    }
}

struct JourneyPlayback: Equatable {
    struct LuckiestFind: Equatable {
        let catchId: CatchID
        let chanceOfFindingSooner: Double
    }

    let journeyName: String
    let companions: [CatchSummary]
    let games: [Games]
    let isPlayerFemale: Bool
    var isPlayerFromSaveFile = false
    var luckiestFind: LuckiestFind? = nil
    var dayNumbers: [Int?] = []
    var startDate: Date? = nil
    var targetCount = 0
    var caughtTargetCount = 0
    var phaseCount = 0
    var includesPhases = true

    var totalDays: Int? {
        return dayNumbers.compactMap { $0 }.max()
    }

    var averageEncounters: Int? {
        let counted = companions.filter { $0.encounters > 0 }
        guard !counted.isEmpty else { return nil }
        return Int((Double(counted.reduce(0) { $0 + $1.encounters }) / Double(counted.count)).rounded())
    }

    var totalEncounters: Int {
        return companions.reduce(0) { $0 + $1.encounters }
    }
}

struct JourneyPlaybackSettings: Equatable {
    var game: Games? = nil
    var scenery: String? = nil
    var weather: String? = nil
    var showsCrown = true
    var includesPhases = true
}

enum JourneyPlaybackKeys {
    static let isPlayerFemale = "journeyPlaybackIsPlayerFemale"
    static let hasChangedSettings = "journeyPlaybackHasChangedSettings"

    static func makeGameKey(for journeyId: JourneyID) -> String {
        return makeKey("game", for: journeyId)
    }

    static func makeSceneryKey(for journeyId: JourneyID) -> String {
        return makeKey("scenery", for: journeyId)
    }

    static func makeWeatherKey(for journeyId: JourneyID) -> String {
        return makeKey("weather", for: journeyId)
    }

    static func makeHidesCrownKey(for journeyId: JourneyID) -> String {
        return makeKey("hidesCrown", for: journeyId)
    }

    static func makeExcludesPhasesKey(for journeyId: JourneyID) -> String {
        return makeKey("excludesPhases", for: journeyId)
    }

    private static func makeKey(_ setting: String, for journeyId: JourneyID) -> String {
        return "journeyPlayback.\(journeyId.rawValue.uuidString).\(setting)"
    }
}
