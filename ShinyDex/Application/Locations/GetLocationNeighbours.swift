import Foundation

struct GetLocationNeighboursQuery {
    let number: Int
    let game: Games
    let area: String
    let method: String
    let condition: String?
    var technique: EncounterArea.Technique? = nil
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
    var setups: [EncounterArea] = []
    var setupId = ""
    var technique: EncounterArea.Technique? = nil
    var expectation: ShinyExpectationSummary? = nil
}

final class GetLocationNeighboursHandler {
    private let pokemonRepository: PokemonRepository
    private let locations: PokemonLocations
    private let expectationFinder: ShinyExpectationFinder?

    init(pokemonRepository: PokemonRepository, locations: PokemonLocations, expectationFinder: ShinyExpectationFinder? = nil) {
        self.pokemonRepository = pokemonRepository
        self.locations = locations
        self.expectationFinder = expectationFinder
    }

    func handle(_ query: GetLocationNeighboursQuery) -> LocationNeighbours? {
        guard let location = locations.findLocations(of: query.number, in: query.game).first(where: {
            $0.area == query.area && $0.method == query.method && $0.condition == query.condition
        }) else { return nil }
        let namesByNumber = Dictionary(pokemonRepository.getAll().map { ($0.number, $0.name) }, uniquingKeysWith: { first, _ in first })
        let technique = query.technique.flatMap { WildEncounterMix.Technique(rawValue: $0.rawValue) }
            .flatMap { WildEncounterMix.findTechniques(at: location).contains($0) ? $0 : nil }
        let ratesByNumber = technique.map { technique in
            Dictionary(WildEncounterMix.make(for: query.number, at: location, using: technique, in: query.game, locations: locations).shares.map { ($0.number, $0.ratePercent) },
                       uniquingKeysWith: { first, _ in first })
        }
        let isRepelling = technique == .repel || technique == .repelWithPressure
        let repelLeadLevel = isRepelling ? location.repelTrick?.leadLevel : nil
        let makeSpecies = { (number: Int, found: EncounterLocation) -> LocationNeighbours.Species in
            let ratePercent = ratesByNumber.map { $0[number] ?? 0 } ?? found.ratePercent
            return LocationNeighbours.Species(number: number, name: namesByNumber[number] ?? "#\(number + 1)", minimumLevel: found.minimumLevel, maximumLevel: found.maximumLevel,
                                              ratePercent: ratePercent, condition: found.condition,
                                              isClearedByRepel: repelLeadLevel.map { found.maximumLevel > 0 && found.maximumLevel < $0 } ?? false)
        }
        let neighbours = locations.findNeighbours(of: location, for: query.number, in: query.game).map { makeSpecies($0.number, $0.location) }
            .sorted { ($0.isClearedByRepel ? 1 : 0, -$0.ratePercent, $0.name) < ($1.isClearedByRepel ? 1 : 0, -$1.ratePercent, $1.name) }
        let setups = locations.findLocations(of: query.number, in: query.game).filter { $0.area == query.area && !$0.isShinyLocked }.map(EncounterArea.init(row:))
        return LocationNeighbours(area: location.area, method: location.method, target: makeSpecies(query.number, location), repelLeadLevel: repelLeadLevel,
                                  neighbours: neighbours, setups: setups, setupId: location.placeIdentifier,
                                  technique: technique.flatMap { EncounterArea.Technique(rawValue: $0.rawValue) },
                                  expectation: expectationFinder?.findExpectation(for: query.number, at: location, using: technique, in: query.game))
    }
}
