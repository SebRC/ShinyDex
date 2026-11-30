import Foundation

struct GetLocationNeighboursQuery {
    let number: Int
    let game: Games
    let area: String
    let method: String
    let condition: String?
}

struct LocationNeighbours: Equatable {
    struct Species: Equatable {
        let number: Int
        let name: String
        let minimumLevel: Int
        let maximumLevel: Int
        let ratePercent: Int
        let condition: String?
        let isClearedByRepel: Bool

        var isOneTime: Bool {
            return ratePercent == 0
        }
    }

    let area: String
    let method: String
    let target: Species
    let repelLeadLevel: Int?
    let neighbours: [Species]
}

final class GetLocationNeighboursHandler {
    private let pokemonRepository: PokemonRepository
    private let locations: PokemonLocations

    init(pokemonRepository: PokemonRepository, locations: PokemonLocations) {
        self.pokemonRepository = pokemonRepository
        self.locations = locations
    }

    func handle(_ query: GetLocationNeighboursQuery) -> LocationNeighbours? {
        guard let location = locations.findLocations(of: query.number, in: query.game).first(where: {
            $0.area == query.area && $0.method == query.method && $0.condition == query.condition
        }) else { return nil }
        let namesByNumber = Dictionary(pokemonRepository.getAll().map { ($0.number, $0.name) }, uniquingKeysWith: { first, _ in first })
        let repelLeadLevel = location.repelTrick?.leadLevel
        let makeSpecies = { (number: Int, found: EncounterLocation) -> LocationNeighbours.Species in
            LocationNeighbours.Species(number: number, name: namesByNumber[number] ?? "#\(number + 1)", minimumLevel: found.minimumLevel, maximumLevel: found.maximumLevel,
                                       ratePercent: found.ratePercent, condition: found.condition,
                                       isClearedByRepel: repelLeadLevel.map { found.maximumLevel > 0 && found.maximumLevel < $0 } ?? false)
        }
        let neighbours = locations.findNeighbours(of: location, for: query.number, in: query.game).map { makeSpecies($0.number, $0.location) }
            .sorted { ($0.isClearedByRepel ? 1 : 0, -$0.ratePercent, $0.name) < ($1.isClearedByRepel ? 1 : 0, -$1.ratePercent, $1.name) }
        return LocationNeighbours(area: location.area, method: location.method, target: makeSpecies(query.number, location), repelLeadLevel: repelLeadLevel, neighbours: neighbours)
    }
}
