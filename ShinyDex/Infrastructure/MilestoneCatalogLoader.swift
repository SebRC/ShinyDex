import Foundation

enum MilestoneCatalogLoader {
    private struct File: Decodable {
        let groups: [Group]
    }

    private struct Group: Decodable {
        let games: [String]
        let milestones: [Entry]
        let stars: [String]
    }

    private struct Entry: Decodable {
        let id: String
        let section: String
        let title: String
        let detail: String?
        let image: String?
        let games: [String]?
    }

    static func load(from resourceLoader: ResourceLoader) -> MilestoneCatalog {
        guard let data = resourceLoader.loadData(ofResource: "milestones", withExtension: "json"),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            return MilestoneCatalog(milestonesByGame: [:])
        }
        var milestonesByGame = [Games: GameMilestones]()
        for group in file.groups {
            for game in group.games.compactMap(Games.init(rawValue:)) {
                milestonesByGame[game] = makeMilestones(of: group, for: game)
            }
        }
        return MilestoneCatalog(milestonesByGame: milestonesByGame)
    }

    private static func makeMilestones(of group: Group, for game: Games) -> GameMilestones {
        let milestones = group.milestones
            .filter { $0.games?.contains(game.rawValue) ?? true }
            .compactMap { entry in
                MilestoneSection(rawValue: entry.section).map { Milestone(id: entry.id, section: $0, title: entry.title, detail: entry.detail, imageName: entry.image) }
            }
        let ids = Set(milestones.map { $0.id })
        return GameMilestones(milestones: milestones, starMilestoneIds: group.stars.filter(ids.contains))
    }
}
