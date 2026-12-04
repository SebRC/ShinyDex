import Foundation

struct HuntingScope: Equatable {
    enum Mode: Equatable {
        case everything
        case ownedGames
        case upToGeneration(Int)
    }

    static let lowestGeneration = 2
    static let highestGeneration = 9
    static let everything = HuntingScope(mode: .everything, isFullOddsOnly: false)

    var mode: Mode
    var isFullOddsOnly: Bool

    init(mode: Mode, isFullOddsOnly: Bool) {
        if case .upToGeneration(let generation) = mode {
            self.mode = .upToGeneration(min(max(generation, HuntingScope.lowestGeneration), HuntingScope.highestGeneration))
        }
        else {
            self.mode = mode
        }
        self.isFullOddsOnly = isFullOddsOnly
    }

    var selectedGeneration: Int? {
        guard case .upToGeneration(let generation) = mode else { return nil }
        return generation
    }
}

struct ActiveHuntingScope: Equatable {
    static let fullOddsMethods: Set<HuntMethod> = [.Encounters]

    let games: Set<Games>
    let regions: [Int]
    let isFullOddsOnly: Bool
    let isLimited: Bool

    init(scope: HuntingScope, ownedGames: Set<Games>) {
        let generationOf = { (game: Games) in GamesList.games[game]?.generation ?? 0 }
        switch scope.mode {
        case .everything:
            games = Set(Games.allCases)
        case .ownedGames:
            games = ownedGames.isEmpty ? Set(Games.allCases) : ownedGames
        case .upToGeneration(let generation):
            games = Set(Games.allCases.filter { (HuntingScope.lowestGeneration...generation).contains(generationOf($0)) })
        }
        let highestGeneration = games.map(generationOf).max() ?? HuntingScope.highestGeneration
        regions = PokedexRegions.all.filter { PokedexRegions.findGeneration(ofRegion: $0) <= highestGeneration }
        isFullOddsOnly = scope.isFullOddsOnly
        isLimited = games.count < Games.allCases.count || scope.isFullOddsOnly
    }

    static func isFullOdds(_ caught: Catch) -> Bool {
        return !caught.isShinyCharmActive && fullOddsMethods.contains(caught.huntMethod)
    }

    func includes(_ game: Games) -> Bool {
        return games.contains(game)
    }

    func includesRegion(_ region: Int) -> Bool {
        return regions.contains(region)
    }

    func counts(_ caught: Catch) -> Bool {
        return includes(caught.game) && (!isFullOddsOnly || ActiveHuntingScope.isFullOdds(caught))
    }

    func allows(_ method: HuntMethod) -> Bool {
        return !isFullOddsOnly || ActiveHuntingScope.fullOddsMethods.contains(method)
    }

    var allowsShinyCharm: Bool {
        return !isFullOddsOnly
    }
}
