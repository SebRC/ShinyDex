import Foundation

enum MilestoneSection: String, CaseIterable {
    case badges
    case trials
    case nobles
    case league
    case pokedex
    case legendaries
    case trainerCard
}

struct Milestone: Equatable {
    let id: String
    let section: MilestoneSection
    let title: String
    let detail: String?
    let imageName: String?

    init(id: String, section: MilestoneSection, title: String, detail: String? = nil, imageName: String? = nil) {
        self.id = id
        self.section = section
        self.title = title
        self.detail = detail
        self.imageName = imageName
    }
}

struct GameMilestones: Equatable {
    static let none = GameMilestones(milestones: [], starMilestoneIds: [])

    let milestones: [Milestone]
    let starMilestoneIds: [String]

    var stars: [Milestone] {
        return starMilestoneIds.compactMap(findMilestone)
    }

    var isEmpty: Bool {
        return milestones.isEmpty
    }

    func findMilestone(_ id: String) -> Milestone? {
        return milestones.first { $0.id == id }
    }

    func findMilestones(in section: MilestoneSection) -> [Milestone] {
        return milestones.filter { $0.section == section }
    }

    func countEarnedStars(completedIds: Set<String>) -> Int {
        return starMilestoneIds.filter(completedIds.contains).count
    }
}

struct MilestoneCatalog {
    private let milestonesByGame: [Games: GameMilestones]

    init(milestonesByGame: [Games: GameMilestones]) {
        self.milestonesByGame = milestonesByGame
    }

    func findMilestones(for game: Games) -> GameMilestones {
        return milestonesByGame[game] ?? .none
    }
}
