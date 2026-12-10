import Foundation

struct GetEvolutionTreeQuery {
    let number: Int
    var includesOutsideScope = false
}

struct EvolutionStep: Equatable {
    enum Kind: Equatable {
        case level
        case item
        case heldItem
        case friendship
        case trade
        case other
    }

    let kind: Kind
    var level: Int? = nil
    var itemId: String? = nil
    var itemName: String? = nil
    var timeOfDay: String? = nil
    var detail: String? = nil
}

struct EvolutionTreeStage: Equatable {
    let number: Int
    let name: String
    let isCaught: Bool
    let isInScope: Bool
    let step: EvolutionStep?
    let evolutions: [EvolutionTreeStage]
}

struct EvolutionTree: Equatable {
    let number: Int
    let firstStages: [EvolutionTreeStage]
    let outsideScopeCount: Int

    var stageCount: Int {
        return EvolutionTree.countStages(in: firstStages) { _ in true }
    }

    var caughtCount: Int {
        return EvolutionTree.countStages(in: firstStages) { $0.isCaught }
    }

    private static func countStages(in stages: [EvolutionTreeStage], matching isCounted: (EvolutionTreeStage) -> Bool) -> Int {
        return stages.reduce(0) { $0 + (isCounted($1) ? 1 : 0) + countStages(in: $1.evolutions, matching: isCounted) }
    }
}

struct GetEvolutionTreeHandler {
    private let pokemonRepository: PokemonRepository
    private let catchRepository: CatchRepository
    private let evolutions: Evolutions
    private let evolutionMethods: EvolutionMethods
    private let availability: GameAvailability
    private let scopeReader: HuntingScopeReader?

    init(pokemonRepository: PokemonRepository, catchRepository: CatchRepository, evolutions: Evolutions, evolutionMethods: EvolutionMethods,
         availability: GameAvailability, scopeReader: HuntingScopeReader? = nil) {
        self.pokemonRepository = pokemonRepository
        self.catchRepository = catchRepository
        self.evolutions = evolutions
        self.evolutionMethods = evolutionMethods
        self.availability = availability
        self.scopeReader = scopeReader
    }

    func handle(_ query: GetEvolutionTreeQuery) -> EvolutionTree {
        let scope = scopeReader?.readActiveScope()
        let isInScope = { (number: Int) -> Bool in
            guard let scope = scope, scope.isLimited else { return true }
            return scope.games.contains { self.availability.findAvailability(of: number, in: $0) != .unavailable }
        }
        let root = evolutions.getRoot(of: query.number)
        let outsideScopeCount = evolutions.getLine(of: query.number).filter { !isInScope($0) }.count
        let firstStages = makeStages(from: root, includesOutsideScope: query.includesOutsideScope, isInScope: isInScope)
        return EvolutionTree(number: query.number, firstStages: firstStages, outsideScopeCount: outsideScopeCount)
    }

    private func makeStages(from number: Int, includesOutsideScope: Bool, isInScope: (Int) -> Bool) -> [EvolutionTreeStage] {
        guard let pokemon = pokemonRepository.get(number: number) else { return [] }
        let laterStages = evolutions.findDirectEvolutions(of: number).flatMap { makeStages(from: $0, includesOutsideScope: includesOutsideScope, isInScope: isInScope) }
        let inScope = isInScope(number)
        guard inScope || includesOutsideScope else { return laterStages }
        return [EvolutionTreeStage(number: number, name: pokemon.name, isCaught: catchRepository.getAll(number: number).contains { !$0.isFailed },
                                   isInScope: inScope, step: evolutionMethods.findMethod(evolvingInto: number).map(GetEvolutionTreeHandler.makeStep),
                                   evolutions: laterStages)]
    }

    private static func makeStep(_ method: EvolutionMethod) -> EvolutionStep {
        let kind: EvolutionStep.Kind
        switch method.kind {
        case .level: kind = .level
        case .item: kind = .item
        case .heldItem: kind = .heldItem
        case .friendship: kind = .friendship
        case .trade: kind = .trade
        case .other: kind = .other
        }
        return EvolutionStep(kind: kind, level: method.level, itemId: method.item?.id, itemName: method.item?.name, timeOfDay: method.timeOfDay, detail: method.detail)
    }
}
