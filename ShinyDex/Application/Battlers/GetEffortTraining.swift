import Foundation

struct GetEffortTrainingQuery {
    let stat: Stat
    let game: Games
    var lead: EffortTraining.Lead? = nil
}

struct EffortTraining: Equatable {
    enum Lead: CaseIterable, Equatable {
        case staticAbility
        case magnetPull
    }

    struct Giver: Equatable {
        let number: Int
        let name: String
        let amount: Int
        let sharePercent: Int
        let condition: String?
    }

    struct Spot: Equatable {
        let area: String
        let method: String
        let condition: String?
        let effortPerBattle: Double
        let givingPercent: Int
        let givers: [Giver]
    }

    struct Place: Equatable {
        let area: String
        let method: String
        let condition: String?
        let ratePercent: Int
    }

    struct Species: Equatable {
        let number: Int
        let name: String
        let amount: Int
        let bestPlace: Place?
    }

    let stat: Stat
    let game: Games
    let givesEffortValues: Bool
    let hasLocationData: Bool
    let spots: [Spot]
    let species: [Species]
    let games: [Games]
    let lead: Lead?
    let leads: [Lead]
}

final class GetEffortTrainingHandler {
    private let pokemonRepository: PokemonRepository
    private let locations: PokemonLocations
    private let yields: EffortYields

    init(pokemonRepository: PokemonRepository, locations: PokemonLocations, yields: EffortYields) {
        self.pokemonRepository = pokemonRepository
        self.locations = locations
        self.yields = yields
    }

    func handle(_ query: GetEffortTrainingQuery) -> EffortTraining {
        let namesByNumber = Dictionary(pokemonRepository.getAll().map { ($0.number, $0.name) }, uniquingKeysWith: { first, _ in first })
        let findName = { (number: Int) in namesByNumber[number] ?? "#\(number + 1)" }
        let hasLocationData = locations.hasData(for: query.game)
        let givesEffortValues = query.game.givesEffortValues
        let leads = EffortTrainingSpots.findLeads(in: query.game, locations: locations).map(makeLead(from:))
        let lead = query.lead.flatMap { leads.contains($0) ? $0 : nil }
        let ability = lead.map(makeAbility(from:))
        let spots = givesEffortValues ? EffortTrainingSpots.rank(for: query.stat, in: query.game, locations: locations, yields: yields, lead: ability).map { spot in
            EffortTraining.Spot(area: spot.area, method: spot.method, condition: spot.condition, effortPerBattle: spot.effortPerBattle, givingPercent: spot.givingPercent,
                                givers: spot.givers.map { EffortTraining.Giver(number: $0.number, name: findName($0.number), amount: $0.amount, sharePercent: $0.sharePercent,
                                                                               condition: $0.condition) })
        } : []
        let species = givesEffortValues ? yields.findNumbers(givingOnly: query.stat).compactMap { number -> EffortTraining.Species? in
            let bestPlace = findBestPlace(of: number, in: query.game, leading: ability)
            guard bestPlace != nil || !hasLocationData else { return nil }
            return EffortTraining.Species(number: number, name: findName(number), amount: yields.findAmount(givenOnlyTo: query.stat, by: number), bestPlace: bestPlace)
        }.sorted { ($1.bestPlace?.ratePercent ?? 0, $1.amount, $0.name) < ($0.bestPlace?.ratePercent ?? 0, $0.amount, $1.name) } : []
        return EffortTraining(stat: query.stat, game: query.game, givesEffortValues: givesEffortValues, hasLocationData: hasLocationData, spots: spots, species: species,
                              games: Games.allCases.filter { $0.givesEffortValues }, lead: lead, leads: leads)
    }

    private func findBestPlace(of number: Int, in game: Games, leading ability: EncounterAbility?) -> EffortTraining.Place? {
        return locations.findLocations(of: number, in: game)
            .filter { $0.canBeDefeated(in: game) }
            .map { (row: $0, rate: $0.findRate(leading: ability) ?? $0.ratePercent) }
            .max { ($0.rate, $1.row.area) < ($1.rate, $0.row.area) }
            .map { EffortTraining.Place(area: $0.row.area, method: $0.row.method, condition: $0.row.condition, ratePercent: $0.rate) }
    }

    private func makeLead(from ability: EncounterAbility) -> EffortTraining.Lead {
        switch ability {
        case .staticAbility: return .staticAbility
        case .magnetPull: return .magnetPull
        }
    }

    private func makeAbility(from lead: EffortTraining.Lead) -> EncounterAbility {
        switch lead {
        case .staticAbility: return .staticAbility
        case .magnetPull: return .magnetPull
        }
    }
}
