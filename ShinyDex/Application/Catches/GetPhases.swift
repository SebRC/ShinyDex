import Foundation

struct GetPhasesQuery {
    enum Source {
        case hunt(number: Int)
        case caught(CatchID)
    }

    let source: Source
}

struct PhaseList: Equatable {
    struct Phase: Equatable {
        let caught: CatchSummary
        let foundAt: Int?
        let encounters: Int
    }

    let targetName: String
    let phases: [Phase]
    let tallyEncounters: Int
    let isHunt: Bool
}

final class GetPhasesHandler {
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let forms: PokemonForms
    private let genders: PokemonGenders

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository, forms: PokemonForms = PokemonForms(), genders: PokemonGenders = PokemonGenders()) {
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.forms = forms
        self.genders = genders
    }

    func handle(_ query: GetPhasesQuery) -> PhaseList? {
        let mapper = CatchSummaryMapper(allPokemon: pokemonRepository.getAll(), forms: forms, genders: genders)
        switch query.source {
        case .hunt(let number):
            guard let hunted = pokemonRepository.get(number: number) else { return nil }
            var previousMark = 0
            let phases = hunted.phases.compactMap { phase -> PhaseList.Phase? in
                defer { previousMark = phase.encounters }
                guard let caught = catchRepository.get(id: phase.catchId), let summary = mapper.makeSummary(of: caught) else { return nil }
                return PhaseList.Phase(caught: summary, foundAt: phase.encounters, encounters: max(phase.encounters - previousMark, 0))
            }
            return PhaseList(targetName: hunted.name, phases: phases, tallyEncounters: max(hunted.encounters - (hunted.phases.last?.encounters ?? 0), 0), isHunt: true)
        case .caught(let catchId):
            guard let target = catchRepository.get(id: catchId.rawValue), let targetName = mapper.namesByNumber[target.number] else { return nil }
            let phaseCatches = CatchRules.sortedByKnownDateFirst(target.phaseCatchIds.compactMap { catchRepository.get(id: $0) })
            let phases = phaseCatches.compactMap { caught -> PhaseList.Phase? in
                guard let summary = mapper.makeSummary(of: caught) else { return nil }
                return PhaseList.Phase(caught: summary, foundAt: target.findPhase(caught.id)?.foundAt, encounters: caught.encounters)
            }
            let timeline = PhaseTimeline(targetEncounters: target.encounters, phases: target.phases,
                                         encountersByPhase: Dictionary(phaseCatches.map { ($0.id, $0.encounters) }, uniquingKeysWith: { first, _ in first }))
            return PhaseList(targetName: targetName, phases: phases, tallyEncounters: timeline.totalEncounters, isHunt: false)
        }
    }
}
