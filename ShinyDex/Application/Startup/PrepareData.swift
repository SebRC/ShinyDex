import Foundation

struct PrepareDataCommand {}

final class PrepareDataHandler {
    static let catchBackfillCompletedKey = "didBackfillCatches_v1"
    static let finalPhaseEncountersSeparatedKey = "didSeparateFinalPhaseEncounters_v1"

    private let pokemonRepository: PokemonRepository
    private let catchRepository: CatchRepository
    private let moveRepository: MoveRepository
    private let resourceLoader: ResourceLoader
    private let keyValueStore: KeyValueStore
    private let evolutions: Evolutions

    init(pokemonRepository: PokemonRepository, catchRepository: CatchRepository, moveRepository: MoveRepository, resourceLoader: ResourceLoader, keyValueStore: KeyValueStore,
         evolutions: Evolutions) {
        self.evolutions = evolutions
        self.pokemonRepository = pokemonRepository
        self.catchRepository = catchRepository
        self.moveRepository = moveRepository
        self.resourceLoader = resourceLoader
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: PrepareDataCommand) {
        let allPokemon = pokemonRepository.getAll()
        let names = resourceLoader.loadLines(ofTextResource: "allGens")
        if allPokemon.isEmpty {
            insertPokemon(names: names, from: 0)
            insertInitialMoves()
            keyValueStore.set(true, forKey: PrepareDataHandler.finalPhaseEncountersSeparatedKey)
            return
        }
        if allPokemon.count != names.count {
            insertPokemon(names: names, from: allPokemon.count)
        }
        backfillCatchesIfNeeded()
        separateFinalPhaseEncountersIfNeeded()
        convertLegacyPhases()
        clearImpossibleCaughtAsStages()
    }

    private func clearImpossibleCaughtAsStages() {
        guard !evolutions.evolvesFrom.isEmpty else { return }
        let impossible = catchRepository.getAll().filter { caught in
            caught.evolvedFrom.map { !evolutions.isEarlierStage($0, of: caught.number) } ?? false
        }
        guard !impossible.isEmpty else { return }
        for caught in impossible {
            caught.evolvedFrom = nil
            catchRepository.update(caught)
        }
        catchRepository.save()
    }

    private func separateFinalPhaseEncountersIfNeeded() {
        guard !keyValueStore.getBool(forKey: PrepareDataHandler.finalPhaseEncountersSeparatedKey) else { return }
        let catches = catchRepository.getAll()
        let catchesById = Dictionary(catches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for caught in catches where !caught.phases.isEmpty {
            caught.removeEarlierPhaseEncounters(using: catchesById)
            catchRepository.update(caught)
        }
        if catchRepository.save() {
            keyValueStore.set(true, forKey: PrepareDataHandler.finalPhaseEncountersSeparatedKey)
        }
    }

    private func convertLegacyPhases() {
        let catches = catchRepository.getAll()
        let legacy = catches.filter { $0.hasLegacyPhases }
        guard !legacy.isEmpty else { return }
        let catchesById = Dictionary(catches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for caught in legacy {
            caught.convertLegacyPhases(using: catchesById)
            catchRepository.update(caught)
        }
        catchRepository.save()
    }

    private func insertPokemon(names: [String], from start: Int) {
        guard start < names.count else { return }
        for number in start..<names.count {
            pokemonRepository.insert(Pokemon(newlyAddedNamed: names[number], number: number))
        }
    }

    private func insertInitialMoves() {
        guard let data = resourceLoader.loadData(ofResource: "initialActiveMoves", withExtension: "json"),
              let moves = try? JSONDecoder().decode([ActiveMove].self, from: data) else { return }
        moveRepository.insert(ActiveMoves(moves: moves, pressureActive: false))
    }

    private func backfillCatchesIfNeeded() {
        guard !keyValueStore.getBool(forKey: PrepareDataHandler.catchBackfillCompletedKey) else { return }
        let existingCounts = CatchRules.countByNumber(catchRepository.getAll().filter { !$0.isFailed })
        let pokemonToBackfill = CatchRules.findPokemonToBackfill(from: pokemonRepository.getAll(), existingCounts: existingCounts)
        for pokemon in pokemonToBackfill {
            catchRepository.insert(Catch(pokemon: pokemon, caughtBall: pokemon.caughtBall, caughtDate: nil))
        }
        if pokemonToBackfill.isEmpty || catchRepository.save() {
            keyValueStore.set(true, forKey: PrepareDataHandler.catchBackfillCompletedKey)
        }
    }
}
