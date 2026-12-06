import Foundation

struct SaveFileSummary: Equatable {
    let id: SaveFileID
    let game: Games
    let label: String
    let trainerName: String?
    let trainerId: Int?
    let language: GameLanguage?
    let livingCount: Int
    let caughtCount: Int
    let isFavourite: Bool
}

struct GameCollection: Equatable {
    struct OwnedGame: Equatable {
        let game: Games
        let saveFiles: [SaveFileSummary]
    }

    let favourites: [SaveFileSummary]
    let ownedGames: [OwnedGame]

    var saveFileCount: Int {
        return ownedGames.reduce(0) { $0 + $1.saveFiles.count }
    }
}

struct SaveFileDetails: Equatable {
    struct LinkedJourney: Equatable {
        let id: JourneyID
        let name: String
    }

    let summary: SaveFileSummary
    let living: [CatchSummary]
    let caughtHere: [CatchSummary]
    let journeys: [LinkedJourney]
    var moveChoices: [CatchID: [SaveFileSummary]] = [:]
    var ground = LivesHereGround.plains
    var weather = LivesHereWeather.auto
    var timeOfDay = LivesHereTimeOfDay.auto
    var residentTraits: [CatchID: LivesHereResidentTraits] = [:]
}

struct LivesHereResidentTraits: Equatable {
    let evolutionLineRoot: Int
    let isWaterType: Bool
}

struct CatchWhereabouts: Equatable {
    struct Stop: Equatable {
        let saveFile: SaveFileSummary
        let isCaught: Bool
        let date: Date
    }

    let origin: SaveFileSummary?
    let home: SaveFileSummary?
    let history: [Stop]
    let saveFiles: [SaveFileSummary]
    let moveChoices: [SaveFileSummary]

    var canUndoMove: Bool {
        return history.last.map { !$0.isCaught } ?? false
    }
}

struct JourneySaveFile: Equatable {
    let linked: SaveFileSummary?
    let choices: [SaveFileSummary]
}

struct SaveFileSummaries {
    let saveFiles: [SaveFile]
    let log: PlacementLog

    init(saveFiles: [SaveFile], placements: [CatchPlacement], catches: [Catch]) {
        self.saveFiles = saveFiles
        let keptCatchIds = Set(catches.filter { !$0.isFailed }.map { $0.id })
        log = PlacementLog(placements: placements.filter { keptCatchIds.contains($0.catchId) }, saveFileIds: Set(saveFiles.map { $0.id }))
    }

    func makeSummary(of saveFile: SaveFile) -> SaveFileSummary {
        return SaveFileSummary(id: SaveFileID(rawValue: saveFile.id), game: saveFile.game, label: saveFile.label, trainerName: saveFile.trainerName,
                               trainerId: saveFile.trainerId, language: saveFile.language, livingCount: log.findCatchIds(livingIn: saveFile.id).count,
                               caughtCount: log.findCatchIds(caughtOn: saveFile.id).count, isFavourite: saveFile.isFavourite)
    }

    func findSummary(of id: UUID?) -> SaveFileSummary? {
        return id.flatMap { id in saveFiles.first { $0.id == id } }.map(makeSummary)
    }

    func makeMoveChoices(for caught: Catch) -> [SaveFileSummary] {
        let home = log.findHome(of: caught.id)
        let sourceGame = saveFiles.first { $0.id == home }?.game ?? caught.game
        return makeSortedSummaries(of: saveFiles.filter { $0.id != home && TransferRules.canMove(number: caught.number, from: sourceGame, to: $0.game) })
    }

    func makeSortedSummaries(of files: [SaveFile]) -> [SaveFileSummary] {
        let gameOrder = Dictionary(uniqueKeysWithValues: Games.allCases.enumerated().map { ($1, $0) })
        return files.sorted { first, second in
            let firstKey = (first.isFavourite ? 0 : 1, gameOrder[first.game] ?? 0, first.createdDate)
            let secondKey = (second.isFavourite ? 0 : 1, gameOrder[second.game] ?? 0, second.createdDate)
            return firstKey < secondKey
        }.map(makeSummary)
    }
}

struct SaveFileProgress: Equatable {
    struct Item: Equatable {
        let id: MilestoneID
        let title: String
        let detail: String?
        let imageName: String?
        let completedDate: Date?

        var isCompleted: Bool {
            return completedDate != nil
        }
    }

    struct Section: Equatable {
        let kind: MilestoneSection
        let items: [Item]

        var completedCount: Int {
            return items.filter { $0.isCompleted }.count
        }
    }

    let sections: [Section]
    let stars: [Item]

    var earnedStars: Int {
        return stars.filter { $0.isCompleted }.count
    }

    var isEmpty: Bool {
        return sections.isEmpty && stars.isEmpty
    }
}
