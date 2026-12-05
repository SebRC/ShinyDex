import Foundation

struct GetHuntPlacesQuery {
    let number: Int
}

struct HuntPlaces: Equatable {
    struct Place: Equatable {
        let game: Games
        let area: String
        let method: String
        let condition: String?
        let technique: EncounterArea.TechniqueOption?
        let expectation: ShinyExpectationSummary
    }

    let isFullOdds: Bool
    let isLimitedToOwnedGames: Bool
    let hasOwnedGames: Bool
    let places: [Place]
}

final class GetHuntPlacesHandler {
    private let suggester: HuntSuggester
    private let scopeReader: HuntingScopeReader
    private let expectationFinder: ShinyExpectationFinder

    init(suggester: HuntSuggester, scopeReader: HuntingScopeReader, expectationFinder: ShinyExpectationFinder) {
        self.suggester = suggester
        self.scopeReader = scopeReader
        self.expectationFinder = expectationFinder
    }

    func handle(_ query: GetHuntPlacesQuery) -> HuntPlaces {
        let scope = scopeReader.readActiveScope()
        let ownedInScope = scope.games.intersection(scopeReader.findOwnedGames())
        let mode = expectationFinder.findMode(in: scope)
        let ownedPlaces = ownedInScope.isEmpty ? [] : suggester.rankPlaces(for: query.number, in: ownedInScope, mode: mode)
        let places = ownedPlaces.isEmpty ? suggester.rankPlaces(for: query.number, in: scope.games, mode: mode) : ownedPlaces
        return HuntPlaces(isFullOdds: mode == .fullOdds, isLimitedToOwnedGames: !ownedPlaces.isEmpty, hasOwnedGames: !ownedInScope.isEmpty,
                          places: places.map(GetHuntPlacesHandler.makePlace))
    }

    private static func makePlace(_ place: HuntPlace) -> HuntPlaces.Place {
        return HuntPlaces.Place(game: place.game, area: place.location.area, method: place.location.method, condition: place.location.condition,
                                technique: place.technique.flatMap { EncounterArea.TechniqueOption(technique: $0, at: place.location) }, expectation: ShinyExpectationSummary(place: place))
    }
}
