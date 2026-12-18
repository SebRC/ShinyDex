import Foundation

struct RestoreBackupCommand {
    let data: Data
}

final class RestoreBackupHandler {
    private let backupRepository: BackupRepository
    private let pokemonRepository: PokemonRepository
    private let appliedRoundEventsRepository: AppliedRoundEventsRepository
    private let keyValueStore: KeyValueStore

    init(backupRepository: BackupRepository, pokemonRepository: PokemonRepository, appliedRoundEventsRepository: AppliedRoundEventsRepository, keyValueStore: KeyValueStore) {
        self.backupRepository = backupRepository
        self.pokemonRepository = pokemonRepository
        self.appliedRoundEventsRepository = appliedRoundEventsRepository
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: RestoreBackupCommand) throws {
        let document = try BackupDocument.decode(from: command.data)
        let catches = document.makeCatches()
        let backup = Backup(
            pokemon: makeChangedPokemon(from: document.pokemon, catches: catches),
            catches: catches,
            hunts: document.makeHunts(),
            journeys: document.makeJourneys(),
            bingoBoards: document.makeBingoBoards(),
            activeMoves: document.makeActiveMoves(),
            encounterLedger: document.makeEncounterLedger(),
            yearlyGoals: document.makeYearlyGoals(),
            dailyEncounters: document.makeDailyEncounters(),
            teams: document.makeTeams(),
            saveFiles: document.makeSaveFiles(),
            catchPlacements: document.makeCatchPlacements(),
            photos: document.makePhotos(),
            unownChallenges: document.makeUnownChallenges())
        try backupRepository.replaceAll(with: backup)
        document.settings?.replaceSettings(in: keyValueStore)
        if let appliedRoundEvents = document.makeAppliedRoundEvents() {
            appliedRoundEventsRepository.save(appliedRoundEvents)
        }
    }

    private func makeChangedPokemon(from records: [BackupDocument.PokemonRecord], catches: [Catch]) -> [Pokemon] {
        let recordsByNumber = Dictionary(records.map { ($0.number, $0) }, uniquingKeysWith: { _, last in last })
        let caughtByNumber = Dictionary(grouping: catches.filter { !$0.isFailed }, by: { $0.number })
        return pokemonRepository.getAll().compactMap { current in
            let restored = Pokemon(newlyAddedNamed: current.name, number: current.number)
            if let record = recordsByNumber[current.number] {
                RestoreBackupHandler.apply(record, to: restored)
            }
            let caught = caughtByNumber[current.number] ?? []
            restored.caughtBall = CatchRules.getLatestBall(of: caught)
            restored.caughtDescription = caught.isEmpty ? "Not Caught" : "Caught"
            return RestoreBackupHandler.hasSameState(restored, current) ? nil : restored
        }
    }

    private static func apply(_ record: BackupDocument.PokemonRecord, to pokemon: Pokemon) {
        pokemon.encounters = record.encounters
        pokemon.isBeingHunted = record.isBeingHunted
        pokemon.generation = record.generation
        pokemon.isShinyCharmActive = record.isShinyCharmActive
        pokemon.shinyOdds = record.shinyOdds
        pokemon.huntMethod = record.huntMethod
        pokemon.increment = record.increment
        pokemon.game = record.game
        pokemon.chain = record.chain ?? pokemon.huntConfiguration.makeChainFromLegacyEncounters(record.encounters)
        pokemon.phases = (record.phases ?? []).map { HuntPhase(catchId: $0.catchId, encounters: $0.encounters) }
    }

    private static func hasSameState(_ first: Pokemon, _ second: Pokemon) -> Bool {
        return first.encounters == second.encounters
            && first.chain == second.chain
            && first.phases == second.phases
            && first.isBeingHunted == second.isBeingHunted
            && first.generation == second.generation
            && first.isShinyCharmActive == second.isShinyCharmActive
            && first.shinyOdds == second.shinyOdds
            && first.huntMethod == second.huntMethod
            && first.increment == second.increment
            && first.game == second.game
            && first.caughtBall == second.caughtBall
            && first.caughtDescription == second.caughtDescription
    }
}
