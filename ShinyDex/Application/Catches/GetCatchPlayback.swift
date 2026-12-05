import Foundation

struct GetCatchPlaybackQuery {
    let catchId: CatchID
}

struct CatchPlayback: Equatable {
    enum EncounterMethod: Equatable {
        case land
        case fishing
        case headbutt
        case rockSmash
        case surfing
    }

    struct WildEncounters: Equatable {
        var encounters: [Int] = []
        var phaseBursts: [[Int]] = []
    }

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
    var routeEncounters: [Int] = []
    var fishingEncounters: [Int] = []
    var fishingPhaseBursts: [[Int]] = []
    var isCaughtByFishing = false
    var headbutt = WildEncounters()
    var rockSmash = WildEncounters()
    var surfing = WildEncounters()
    var chosenAreaMethod: EncounterMethod? = nil
    var encounterAreas: [EncounterArea] = []
    var giftArea: String? = nil
}

struct CatchPlaybackSettings: Equatable {
    var scenery: String? = nil
    var weather: String? = nil
    var includesPhases = true
    var style: String? = nil
    var encounterArea: String? = nil
    var technique: String? = nil
}

enum CatchPlaybackKeys {
    static let scenery = "catchPlaybackScenery"
    static let weather = "catchPlaybackWeather"
    static let excludesPhases = "catchPlaybackExcludesPhases"
    static let style = "catchPlaybackStyle"

    static let encounterArea = "catchPlaybackEncounterArea"
    static let technique = "catchPlaybackTechnique"

    static func makeSceneryKey(for number: Int) -> String {
        return "\(scenery).\(number)"
    }

    static func makeStyleKey(for number: Int) -> String {
        return "\(style).\(number)"
    }

    static func makeEncounterAreaKey(for catchId: CatchID) -> String {
        return "\(encounterArea).\(catchId.rawValue.uuidString)"
    }

    static func makeTechniqueKey(for catchId: CatchID) -> String {
        return "\(technique).\(catchId.rawValue.uuidString)"
    }
}

final class GetCatchPlaybackHandler {
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let keyValueStore: KeyValueStore
    private let evolutions: Evolutions
    private let evolutionMethods: EvolutionMethods
    private let forms: PokemonForms
    private let genders: PokemonGenders
    private let locations: PokemonLocations

    static let encounterSequenceLength = 30

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository, keyValueStore: KeyValueStore, evolutions: Evolutions,
         evolutionMethods: EvolutionMethods = EvolutionMethods(), forms: PokemonForms = PokemonForms(), genders: PokemonGenders = PokemonGenders(),
         locations: PokemonLocations = PokemonLocations()) {
        self.locations = locations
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
        let timeline = PhaseTimeline(targetEncounters: caught.encounters, phases: listed.compactMap { caught.findPhase($0.caught.id.rawValue) },
                                     encountersByPhase: Dictionary(listed.map { ($0.caught.id.rawValue, $0.encounters) }, uniquingKeysWith: { first, _ in first }))
        let phases = listed.map { phase in
            PhaseList.Phase(caught: phase.caught, foundAt: timeline.findMark(of: phase.caught.id.rawValue), encounters: phase.encounters)
        }.sorted { ($0.foundAt ?? 0) < ($1.foundAt ?? 0) }
        let caughtAs = stages.first?.number ?? caught.number
        let areas = WildEncounterMix.findAreas(for: caughtAs, in: caught.game, locations: locations)
        let savedArea = keyValueStore.getString(forKey: CatchPlaybackKeys.makeEncounterAreaKey(for: query.catchId))
        let findBest = { (rows: [EncounterLocation]) in rows.max { $0.ratePercent < $1.ratePercent } }
        let bestLandArea = findBest(areas.filter { WildEncounterMix.findHabitat(of: $0) == .land })
        let bestFishingArea = findBest(areas.filter(WildEncounterMix.isFishing))
        let chosenArea = areas.first { $0.placeIdentifier == savedArea } ?? bestLandArea ?? bestFishingArea ?? findBest(areas)
        let technique = keyValueStore.getString(forKey: CatchPlaybackKeys.makeTechniqueKey(for: query.catchId)).flatMap(WildEncounterMix.Technique.init(rawValue:))
            .flatMap { technique in chosenArea.flatMap { WildEncounterMix.findTechniques(at: $0).contains(technique) ? technique : nil } }
        let scenery = keyValueStore.getString(forKey: CatchPlaybackKeys.makeSceneryKey(for: caught.number)) ?? keyValueStore.getString(forKey: CatchPlaybackKeys.scenery)
        let settings = CatchPlaybackSettings(scenery: scenery,
                                             weather: keyValueStore.getString(forKey: CatchPlaybackKeys.weather),
                                             includesPhases: !keyValueStore.getBool(forKey: CatchPlaybackKeys.excludesPhases),
                                             style: keyValueStore.getString(forKey: CatchPlaybackKeys.makeStyleKey(for: caught.number)),
                                             encounterArea: chosenArea?.placeIdentifier, technique: technique?.rawValue)
        let routeMix = chosenArea.map { WildEncounterMix.make(for: caughtAs, at: $0, using: technique, in: caught.game, locations: locations) }
        let chosenHabitat = chosenArea.map(WildEncounterMix.findHabitat)
        let isChosenAreaFishing = chosenHabitat == .water
        let routeEncounters = routeMix?.makeSequence(length: GetCatchPlaybackHandler.encounterSequenceLength) ?? []
        let findMarks = phases.map { $0.foundAt ?? 0 }
        let makeWildEncounters = { (habitat: WildEncounterMix.Habitat) -> CatchPlayback.WildEncounters in
            let mix = chosenHabitat == habitat ? routeMix : WildEncounterMix.find(for: caughtAs, in: caught.game, habitat: habitat, locations: self.locations)
            let encounters = mix?.makeSequence(length: GetCatchPlaybackHandler.encounterSequenceLength) ?? []
            return CatchPlayback.WildEncounters(encounters: encounters, phaseBursts: PhaseBurst.makeBursts(forFindsAt: findMarks, from: encounters.isEmpty ? routeEncounters : encounters))
        }
        let fishing = makeWildEncounters(.water)
        let stageEvolutions = stages.dropFirst().map { stage in evolutionMethods.findMethod(evolvingInto: stage.number).map(GetCatchPlaybackHandler.makeEvolution) }
        return CatchPlayback(caught: summary, totalEncounters: timeline.totalEncounters,
                             chanceOfFindingSooner: CatchOdds.calculateChanceOfFindingSooner(caught), stages: stages, evolutions: stageEvolutions, phases: phases, isPlayerFemale: keyValueStore.getBool(forKey: JourneyPlaybackKeys.isPlayerFemale), settings: settings,
                             routeEncounters: routeEncounters, fishingEncounters: fishing.encounters, fishingPhaseBursts: fishing.phaseBursts,
                             isCaughtByFishing: caught.huntMethod == .ChainFishing || isChosenAreaFishing,
                             headbutt: makeWildEncounters(.tree), rockSmash: makeWildEncounters(.rock), surfing: makeWildEncounters(.surf),
                             chosenAreaMethod: chosenHabitat.map(GetCatchPlaybackHandler.makeEncounterMethod),
                             encounterAreas: areas.map(EncounterArea.init(row:)),
                             giftArea: locations.findLocations(of: caughtAs, in: caught.game).first { $0.method.hasPrefix("Gift") }?.area)
    }

    private static func makeEncounterMethod(_ habitat: WildEncounterMix.Habitat) -> CatchPlayback.EncounterMethod {
        switch habitat {
        case .land: return .land
        case .water: return .fishing
        case .tree: return .headbutt
        case .rock: return .rockSmash
        case .surf: return .surfing
        }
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
