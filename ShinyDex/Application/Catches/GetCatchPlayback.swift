import Foundation

struct GetCatchPlaybackQuery {
    let catchId: CatchID
}

struct CatchPlayback: Equatable {
    struct Evolution: Equatable {
        enum Kind: Equatable {
            case level
            case item
            case heldItem
            case friendship
            case trade
            case other
        }

        let kind: Kind
        let level: Int?
        let itemId: String?
        let itemName: String?
        let timeOfDay: String?
        let detail: String?
    }

    let caught: CatchSummary
    let totalEncounters: Int
    let chanceOfFindingSooner: Double?
    let stages: [NamedPokemon]
    let evolutions: [Evolution?]
    let phases: [PhaseList.Phase]
    let isPlayerFemale: Bool
    let settings: CatchPlaybackSettings
}

struct CatchPlaybackSettings: Equatable {
    var scenery: String? = nil
    var weather: String? = nil
    var includesPhases = true
    var style: String? = nil
}

enum CatchPlaybackKeys {
    static let scenery = "catchPlaybackScenery"
    static let weather = "catchPlaybackWeather"
    static let excludesPhases = "catchPlaybackExcludesPhases"
    static let style = "catchPlaybackStyle"
}

final class GetCatchPlaybackHandler {
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let keyValueStore: KeyValueStore
    private let evolutions: Evolutions
    private let evolutionMethods: EvolutionMethods
    private let forms: PokemonForms
    private let genders: PokemonGenders

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository, keyValueStore: KeyValueStore, evolutions: Evolutions,
         evolutionMethods: EvolutionMethods = EvolutionMethods(), forms: PokemonForms = PokemonForms(), genders: PokemonGenders = PokemonGenders()) {
        self.evolutionMethods = evolutionMethods
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.keyValueStore = keyValueStore
        self.evolutions = evolutions
        self.forms = forms
        self.genders = genders
    }

    func handle(_ query: GetCatchPlaybackQuery) -> CatchPlayback? {
        let mapper = CatchSummaryMapper(allPokemon: pokemonRepository.getAll(), forms: forms, genders: genders)
        guard let caught = catchRepository.get(id: query.catchId.rawValue), let summary = mapper.makeSummary(of: caught) else { return nil }
        let stages = findEvolutionPath(from: caught.evolvedFrom ?? caught.number, to: caught.number).compactMap { number in
            mapper.namesByNumber[number].map { NamedPokemon(number: number, name: $0) }
        }
        let listed = GetPhasesHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, forms: forms, genders: genders)
            .handle(GetPhasesQuery(source: .caught(query.catchId)))?.phases ?? []
        let earlierHuntEncounters = listed.filter { $0.foundAt == nil }.reduce(0) { $0 + $1.encounters }
        var earlierCursor = 0
        let phases = listed.map { phase -> PhaseList.Phase in
            if let mark = phase.foundAt {
                return PhaseList.Phase(caught: phase.caught, foundAt: earlierHuntEncounters + mark, encounters: phase.encounters)
            }
            earlierCursor += phase.encounters
            return PhaseList.Phase(caught: phase.caught, foundAt: earlierCursor, encounters: phase.encounters)
        }.sorted { ($0.foundAt ?? 0) < ($1.foundAt ?? 0) }
        let settings = CatchPlaybackSettings(scenery: keyValueStore.getString(forKey: CatchPlaybackKeys.scenery),
                                             weather: keyValueStore.getString(forKey: CatchPlaybackKeys.weather),
                                             includesPhases: !keyValueStore.getBool(forKey: CatchPlaybackKeys.excludesPhases),
                                             style: keyValueStore.getString(forKey: CatchPlaybackKeys.style))
        let stageEvolutions = stages.dropFirst().map { stage in evolutionMethods.findMethod(evolvingInto: stage.number).map(GetCatchPlaybackHandler.makeEvolution) }
        return CatchPlayback(caught: summary, totalEncounters: caught.encounters + earlierHuntEncounters,
                             chanceOfFindingSooner: CatchOdds.calculateChanceOfFindingSooner(caught), stages: stages, evolutions: stageEvolutions, phases: phases, isPlayerFemale: keyValueStore.getBool(forKey: JourneyPlaybackKeys.isPlayerFemale), settings: settings)
    }

    private static func makeEvolution(_ method: EvolutionMethod) -> CatchPlayback.Evolution {
        let kind: CatchPlayback.Evolution.Kind
        switch method.kind {
        case .level: kind = .level
        case .item: kind = .item
        case .heldItem: kind = .heldItem
        case .friendship: kind = .friendship
        case .trade: kind = .trade
        case .other: kind = .other
        }
        return CatchPlayback.Evolution(kind: kind, level: method.level, itemId: method.item?.id, itemName: method.item?.name, timeOfDay: method.timeOfDay, detail: method.detail)
    }

    private func findEvolutionPath(from original: Int, to current: Int) -> [Int] {
        var path = [current]
        while path[0] != original, let parent = evolutions.getParent(of: path[0]), !path.contains(parent) {
            path.insert(parent, at: 0)
        }
        return path[0] == original ? path : [original, current]
    }
}
