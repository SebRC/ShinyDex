import XCTest
@testable import ShinyDex

final class CatchHandlerTests: XCTestCase {
    private var pokemon: InMemoryPokemonRepository!
    private var catches: InMemoryCatchRepository!
    private let bulbasaur = 0, ivysaur = 1, venusaur = 2

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: ["Bulbasaur", "Ivysaur", "Venusaur"])
        catches = InMemoryCatchRepository()
    }

    private func makeDay(_ day: Int) -> Date {
        return DateComponents(calendar: Calendar(identifier: .gregorian), year: 2025, month: 2, day: day).date!
    }

    private func log(_ number: Int, ball: String, on date: Date) {
        LogCatchHandler(catchRepository: catches, pokemonRepository: pokemon, ledgerRepository: InMemoryEncounterLedgerRepository()).handle(LogCatchCommand(number: number, outcome: .caught(ball: ball), date: date))
    }

    private func getSpeciesCatches(_ number: Int) -> [CatchSummary] {
        return GetCatchesHandler(catchRepository: catches, pokemonRepository: pokemon).handle(GetCatchesQuery(scope: .species(number), includingFailed: true))
    }

    func test_logCatch_showsTheLatestBallOnThePokemon() {
        log(bulbasaur, ball: "ultra", on: makeDay(5))
        log(bulbasaur, ball: "poke", on: makeDay(1))

        XCTAssertEqual(getSpeciesCatches(bulbasaur).map { $0.caughtBall }, ["poke", "ultra"], "Oldest first")
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtBall, "ultra")
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtDescription, "Caught")
    }

    func test_gotAway_isRecorded_butDoesNotMarkThePokemonCaught() {
        LogCatchHandler(catchRepository: catches, pokemonRepository: pokemon, ledgerRepository: InMemoryEncounterLedgerRepository()).handle(LogCatchCommand(number: ivysaur, outcome: .gotAway, date: makeDay(1)))

        XCTAssertEqual(getSpeciesCatches(ivysaur).map { $0.isFailed }, [true])
        XCTAssertEqual(pokemon.get(number: ivysaur)?.caughtBall, "none")
    }

    func test_removeLatestCatch_removesTheNewest_andReportsWhenThereIsNone() {
        let remove = RemoveLatestCatchHandler(catchRepository: catches, deleteCatch: DeleteCatchHandler(catchRepository: catches, pokemonRepository: pokemon))
        log(bulbasaur, ball: "poke", on: makeDay(1))
        log(bulbasaur, ball: "dusk", on: makeDay(9))

        XCTAssertTrue(remove.handle(RemoveLatestCatchCommand(number: bulbasaur)))
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtBall, "poke")
        XCTAssertTrue(remove.handle(RemoveLatestCatchCommand(number: bulbasaur)))
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtDescription, "Not Caught")
        XCTAssertFalse(remove.handle(RemoveLatestCatchCommand(number: bulbasaur)))
    }

    func test_deleteCatch_removesOnlyThatCatch_andKeepsTheLatestBallOnThePokemon() {
        log(bulbasaur, ball: "poke", on: makeDay(1))
        log(bulbasaur, ball: "great", on: makeDay(4))
        log(bulbasaur, ball: "dusk", on: makeDay(9))
        let delete = DeleteCatchHandler(catchRepository: catches, pokemonRepository: pokemon)

        delete.handle(DeleteCatchCommand(catchId: getSpeciesCatches(bulbasaur)[1].id))
        XCTAssertEqual(getSpeciesCatches(bulbasaur).map { $0.caughtBall }, ["poke", "dusk"])
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtBall, "dusk")

        delete.handle(DeleteCatchCommand(catchId: getSpeciesCatches(bulbasaur)[1].id))
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtBall, "poke", "Deleting the newest falls back to the next latest ball")

        delete.handle(DeleteCatchCommand(catchId: getSpeciesCatches(bulbasaur)[0].id))
        XCTAssertTrue(getSpeciesCatches(bulbasaur).isEmpty)
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtDescription, "Not Caught")
    }

    func test_updateCatch_changesTheCatch_andFailsCleanlyWhenTheSaveFails() throws {
        log(bulbasaur, ball: "poke", on: makeDay(1))
        let id = getSpeciesCatches(bulbasaur)[0].id
        let update = UpdateCatchHandler(catchRepository: catches, pokemonRepository: pokemon)

        try update.handle(UpdateCatchCommand(catchId: id, change: .ball("master")))
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtBall, "master")

        catches.failsToSave = true
        XCTAssertThrowsError(try update.handle(UpdateCatchCommand(catchId: id, change: .encounters(500))))
        XCTAssertEqual(getSpeciesCatches(bulbasaur)[0].encounters, 0, "A failed save leaves the stored catch as it was")
        XCTAssertThrowsError(try update.handle(UpdateCatchCommand(catchId: CatchID(rawValue: UUID()), change: .encounters(1))))
    }

    func test_updateCatch_setsAndClearsNicknameGenderNatureAndIVs() throws {
        log(bulbasaur, ball: "poke", on: makeDay(1))
        let id = getSpeciesCatches(bulbasaur)[0].id
        let update = UpdateCatchHandler(catchRepository: catches, pokemonRepository: pokemon)
        let ivs = IndividualValues().setting(31, for: .speed)

        try update.handle(UpdateCatchCommand(catchId: id, change: .nickname("  Sprout  ")))
        try update.handle(UpdateCatchCommand(catchId: id, change: .gender(.male)))
        try update.handle(UpdateCatchCommand(catchId: id, change: .nature(.jolly)))
        try update.handle(UpdateCatchCommand(catchId: id, change: .ivs(ivs)))

        let updated = getSpeciesCatches(bulbasaur)[0]
        XCTAssertEqual(updated.nickname, "Sprout", "Nicknames are trimmed")
        XCTAssertEqual(updated.gender, .male)
        XCTAssertEqual(updated.nature, .jolly)
        XCTAssertEqual(updated.ivs, ivs)

        try update.handle(UpdateCatchCommand(catchId: id, change: .nickname("   ")))
        try update.handle(UpdateCatchCommand(catchId: id, change: .gender(nil)))
        try update.handle(UpdateCatchCommand(catchId: id, change: .nature(nil)))

        let cleared = getSpeciesCatches(bulbasaur)[0]
        XCTAssertNil(cleared.nickname, "A blank nickname removes it")
        XCTAssertNil(cleared.gender)
        XCTAssertNil(cleared.nature)
    }

    func test_evolveCatch_movesItToTheTarget_andBackClearsTheOrigin() throws {
        log(bulbasaur, ball: "poke", on: makeDay(1))
        let id = getSpeciesCatches(bulbasaur)[0].id
        let evolve = EvolveCatchHandler(catchRepository: catches, pokemonRepository: pokemon, evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))

        try evolve.handle(EvolveCatchCommand(catchId: id, targetNumber: venusaur))
        XCTAssertTrue(getSpeciesCatches(bulbasaur).isEmpty)
        XCTAssertEqual(getSpeciesCatches(venusaur).first?.evolvedFrom, bulbasaur)
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtBall, "none")
        XCTAssertEqual(pokemon.get(number: venusaur)?.caughtBall, "poke")

        try evolve.handle(EvolveCatchCommand(catchId: id, targetNumber: bulbasaur))
        XCTAssertNil(getSpeciesCatches(bulbasaur).first?.evolvedFrom)
    }

    func test_evolveCatch_downBelowWhatItWasCaughtAs_leavesItCaughtAsTheNewStage() throws {
        log(venusaur, ball: "poke", on: makeDay(1))
        let id = getSpeciesCatches(venusaur)[0].id
        let evolve = EvolveCatchHandler(catchRepository: catches, pokemonRepository: pokemon, evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))

        try evolve.handle(EvolveCatchCommand(catchId: id, targetNumber: bulbasaur))

        XCTAssertNil(getSpeciesCatches(bulbasaur).first?.evolvedFrom)
    }

    func test_evolveCatch_downToAStageAfterWhatItWasCaughtAs_keepsWhatItWasCaughtAs() throws {
        log(bulbasaur, ball: "poke", on: makeDay(1))
        let id = getSpeciesCatches(bulbasaur)[0].id
        let evolve = EvolveCatchHandler(catchRepository: catches, pokemonRepository: pokemon, evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))

        try evolve.handle(EvolveCatchCommand(catchId: id, targetNumber: venusaur))
        try evolve.handle(EvolveCatchCommand(catchId: id, targetNumber: ivysaur))

        XCTAssertEqual(getSpeciesCatches(ivysaur).first?.evolvedFrom, bulbasaur)
    }

    func test_prepareData_clearsCaughtAsStagesThatComeAfterTheCurrentStage() throws {
        let impossible = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false, caughtDate: makeDay(1))
        impossible.evolvedFrom = venusaur
        let evolved = Catch(number: venusaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false, caughtDate: makeDay(2))
        evolved.evolvedFrom = bulbasaur
        [impossible, evolved].forEach { catches.insert($0) }
        catches.save()
        let resources = StubResourceLoader()
        resources.textResources["allGens"] = ["Bulbasaur", "Ivysaur", "Venusaur"]

        PrepareDataHandler(pokemonRepository: pokemon, catchRepository: catches, moveRepository: InMemoryMoveRepository(), resourceLoader: resources,
                           keyValueStore: InMemoryKeyValueStore(), evolutions: Evolutions(evolvesFrom: [-1, 0, 1])).handle(PrepareDataCommand())

        XCTAssertNil(catches.get(id: impossible.id)?.evolvedFrom)
        XCTAssertEqual(catches.get(id: evolved.id)?.evolvedFrom, bulbasaur)
    }

    func test_catchDetails_includeEvolutionTargets_positionAndLuck() {
        log(bulbasaur, ball: "poke", on: makeDay(1))
        log(bulbasaur, ball: "great", on: makeDay(2))
        let second = getSpeciesCatches(bulbasaur)[1].id
        try? UpdateCatchHandler(catchRepository: catches, pokemonRepository: pokemon).handle(UpdateCatchCommand(catchId: second, change: .encounters(8192)))
        let evolutions = Evolutions(evolvesFrom: [-1, 0, 1])

        let details = GetCatchDetailsHandler(catchRepository: catches, pokemonRepository: pokemon, evolutions: evolutions).handle(GetCatchDetailsQuery(catchId: second))

        XCTAssertEqual(details?.summary.pokemonName, "Bulbasaur")
        XCTAssertEqual(details?.evolutionTargets.map { $0.name }, ["Ivysaur", "Venusaur"])
        XCTAssertEqual(details?.position, 1)
        XCTAssertEqual(details?.speciesCatchCount, 2)
        XCTAssertEqual(details?.odds, 8192)
        XCTAssertEqual(details?.chanceOfFindingSooner ?? 0, 63.2, accuracy: 0.1)
    }

    func test_statistics_mapRecordsToSummaries() {
        log(bulbasaur, ball: "poke", on: makeDay(1))
        let id = getSpeciesCatches(bulbasaur)[0].id
        try? UpdateCatchHandler(catchRepository: catches, pokemonRepository: pokemon).handle(UpdateCatchCommand(catchId: id, change: .encounters(42)))

        let statistics = GetCatchStatisticsHandler(catchRepository: catches, pokemonRepository: pokemon, ledgerRepository: InMemoryEncounterLedgerRepository(), yearlyGoalRepository: InMemoryYearlyGoalRepository(), dailyEncountersRepository: InMemoryDailyEncountersRepository()).handle(GetCatchStatisticsQuery())

        XCTAssertEqual(statistics.foundCount, 1)
        XCTAssertEqual(statistics.shortestHunts.first?.hunt.pokemonName, "Bulbasaur")
        XCTAssertEqual(statistics.shortestHunts.first?.chanceOfFindingSooner ?? 0, Double.getProbability(encounters: 42, odds: 8192), accuracy: 0.0001)
        XCTAssertEqual(statistics.ballUsage.map { $0.key }, ["poke"])
        XCTAssertEqual(statistics.months.reduce(0) { $0 + $1.foundCount }, 1)
        XCTAssertEqual(statistics.weekdays.reduce(0) { $0 + $1.foundCount }, 1)
        XCTAssertEqual(statistics.luckiestDates, [])
    }

    // MARK: Phases

    private func huntVenusaur(encounters: Int) {
        let hunted = pokemon.get(number: venusaur)!
        hunted.encounters = encounters
        hunted.game = .Platinum
        hunted.huntMethod = .Masuda
        hunted.isShinyCharmActive = true
        pokemon.save(hunted)
    }

    private func setVenusaurEncounters(_ encounters: Int) {
        let hunted = pokemon.get(number: venusaur)!
        hunted.encounters = encounters
        pokemon.save(hunted)
    }

    private func logPhase(found number: Int, outcome: LogCatchCommand.Outcome = .caught(ball: "dive")) {
        LogPhaseHandler(catchRepository: catches, pokemonRepository: pokemon, ledgerRepository: InMemoryEncounterLedgerRepository())
            .handle(LogPhaseCommand(huntedNumber: venusaur, foundNumber: number, outcome: outcome, date: makeDay(3)))
    }

    private func getPhases(_ source: GetPhasesQuery.Source) -> PhaseList? {
        return GetPhasesHandler(catchRepository: catches, pokemonRepository: pokemon).handle(GetPhasesQuery(source: source))
    }

    func test_logPhase_logsTheOtherShinyWithTheHuntsSettings_andTheEncountersSinceTheLastPhase() {
        huntVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        setVenusaurEncounters(750)
        logPhase(found: ivysaur, outcome: .gotAway)

        let bulbasaurPhase = catches.getAll(number: bulbasaur).first!
        let ivysaurPhase = catches.getAll(number: ivysaur).first!
        XCTAssertEqual(bulbasaurPhase.encounters, 300)
        XCTAssertEqual(bulbasaurPhase.game, .Platinum)
        XCTAssertEqual(bulbasaurPhase.huntMethod, .Masuda)
        XCTAssertTrue(bulbasaurPhase.isShinyCharmActive)
        XCTAssertEqual(bulbasaurPhase.caughtBall, "dive")
        XCTAssertEqual(ivysaurPhase.encounters, 450)
        XCTAssertTrue(ivysaurPhase.isFailed)
        XCTAssertEqual(pokemon.get(number: venusaur)?.phases, [HuntPhase(catchId: bulbasaurPhase.id, encounters: 300), HuntPhase(catchId: ivysaurPhase.id, encounters: 750)])
        XCTAssertEqual(pokemon.get(number: bulbasaur)?.caughtBall, "dive")
    }

    func test_huntPhases_listEachPhase_andTheEncountersSinceTheLast() throws {
        huntVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        setVenusaurEncounters(1000)

        let list = try XCTUnwrap(getPhases(.hunt(number: venusaur)))

        XCTAssertEqual(list.phases.map { $0.caught.number }, [bulbasaur])
        XCTAssertEqual(list.phases.map { $0.foundAt }, [300])
        XCTAssertEqual(list.phases.map { $0.encounters }, [300])
        XCTAssertEqual(list.tallyEncounters, 700)
        XCTAssertTrue(list.isHunt)
        XCTAssertEqual(GetPokemonDetailsHandler(pokemonRepository: pokemon, catchRepository: catches, odds: OddsService(), probability: ProbabilityService())
            .handle(GetPokemonDetailsQuery(number: venusaur))?.encountersThisPhase, 700)
    }

    func test_loggingTheTarget_movesItsPhasesOntoTheCatch_andKeepsOnlyTheFinalPhasesEncounters() throws {
        huntVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        setVenusaurEncounters(1000)
        log(venusaur, ball: "ultra", on: makeDay(4))

        let target = try XCTUnwrap(catches.getAll(number: venusaur).first)
        let phase = try XCTUnwrap(catches.getAll(number: bulbasaur).first)
        XCTAssertEqual(target.phases, [CatchPhase(catchId: phase.id, foundAt: 300)])
        XCTAssertEqual(target.encounters, 700)
        XCTAssertEqual(pokemon.get(number: venusaur)?.phases, [])
        let list = try XCTUnwrap(getPhases(.caught(CatchID(rawValue: target.id))))
        XCTAssertEqual(list.phases.map { $0.encounters }, [300])
        XCTAssertEqual(list.tallyEncounters, 1000)
        XCTAssertFalse(list.isHunt)
        XCTAssertEqual(GetCatchDetailsHandler(catchRepository: catches, pokemonRepository: pokemon, evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))
            .handle(GetCatchDetailsQuery(catchId: CatchID(rawValue: target.id)))?.phaseCount, 1)
    }

    func test_unlinkingAPhase_keepsTheShiny_andResettingTheCounterClearsPhases() {
        huntVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        logPhase(found: ivysaur)
        let bulbasaurPhase = catches.getAll(number: bulbasaur).first!

        UnlinkPhaseHandler(pokemonRepository: pokemon).handle(UnlinkPhaseCommand(huntedNumber: venusaur, catchId: CatchID(rawValue: bulbasaurPhase.id)))

        XCTAssertEqual(pokemon.get(number: venusaur)?.phases.count, 1)
        XCTAssertEqual(catches.getAll(number: bulbasaur).count, 1)

        ChangeEncountersHandler(pokemonRepository: pokemon, catchRepository: catches, ledgerRepository: InMemoryEncounterLedgerRepository(),
                                dailyEncountersRepository: InMemoryDailyEncountersRepository(), odds: OddsService())
            .handle(ChangeEncountersCommand(number: venusaur, change: .set(0)))

        XCTAssertEqual(pokemon.get(number: venusaur)?.phases, [])
        XCTAssertEqual(catches.getAll().count, 2)
    }

    func test_pastPhases_canBeLinkedToAFinishedCatch_onceEach() throws {
        log(bulbasaur, ball: "poke", on: makeDay(1))
        log(ivysaur, ball: "great", on: makeDay(2))
        log(venusaur, ball: "ultra", on: makeDay(3))
        let target = CatchID(rawValue: catches.getAll(number: venusaur).first!.id)
        let bulbasaurId = CatchID(rawValue: catches.getAll(number: bulbasaur).first!.id)
        let ivysaurId = CatchID(rawValue: catches.getAll(number: ivysaur).first!.id)
        let change = ChangeCatchPhasesHandler(catchRepository: catches, pokemonRepository: pokemon)
        let candidates = { GetPhaseCandidatesHandler(catchRepository: self.catches, pokemonRepository: self.pokemon).handle(GetPhaseCandidatesQuery(catchId: target)).map { $0.id } }

        XCTAssertEqual(candidates(), [ivysaurId, bulbasaurId], "Newest first, leaving out the target itself")

        change.handle(ChangeCatchPhasesCommand(catchId: target, change: .link(bulbasaurId)))
        change.handle(ChangeCatchPhasesCommand(catchId: target, change: .link(bulbasaurId)))
        change.handle(ChangeCatchPhasesCommand(catchId: target, change: .link(target)))

        XCTAssertEqual(catches.get(id: target.rawValue)?.phaseCatchIds, [bulbasaurId.rawValue])
        XCTAssertEqual(candidates(), [ivysaurId])
        XCTAssertEqual(getPhases(.caught(target))?.phases.map { $0.caught.id }, [bulbasaurId])

        change.handle(ChangeCatchPhasesCommand(catchId: target, change: .unlink(bulbasaurId)))

        XCTAssertEqual(catches.get(id: target.rawValue)?.phaseCatchIds, [])
        XCTAssertEqual(catches.getAll().count, 3)
    }

    func test_linkedPhases_areNumberedByCatchDate_notByWhenTheyWereLinked() throws {
        log(bulbasaur, ball: "poke", on: makeDay(5))
        log(ivysaur, ball: "great", on: makeDay(2))
        log(venusaur, ball: "ultra", on: makeDay(9))
        let target = CatchID(rawValue: catches.getAll(number: venusaur).first!.id)
        let change = ChangeCatchPhasesHandler(catchRepository: catches, pokemonRepository: pokemon)
        change.handle(ChangeCatchPhasesCommand(catchId: target, change: .link(CatchID(rawValue: catches.getAll(number: bulbasaur).first!.id))))
        change.handle(ChangeCatchPhasesCommand(catchId: target, change: .link(CatchID(rawValue: catches.getAll(number: ivysaur).first!.id))))

        let list = try XCTUnwrap(getPhases(.caught(target)))

        XCTAssertEqual(list.phases.map { $0.caught.number }, [ivysaur, bulbasaur])
    }

    func test_phaseCandidates_leaveOutShiniesAlreadyLinkedToARunningHunt() {
        huntVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        log(ivysaur, ball: "great", on: makeDay(2))
        let ivysaurCatch = CatchID(rawValue: catches.getAll(number: ivysaur).first!.id)

        let candidates = GetPhaseCandidatesHandler(catchRepository: catches, pokemonRepository: pokemon).handle(GetPhaseCandidatesQuery(catchId: ivysaurCatch))

        XCTAssertEqual(candidates.map { $0.number }, [])
    }

    private func logEarlierShiny(_ number: Int, encounters: Int, on date: Date) -> CatchID {
        log(number, ball: "poke", on: date)
        let logged = catches.getAll(number: number).first!
        logged.encounters = encounters
        catches.update(logged)
        return CatchID(rawValue: logged.id)
    }

    private func addEarlierPhase(_ catchId: CatchID) {
        AddEarlierPhaseHandler(catchRepository: catches, pokemonRepository: pokemon).handle(AddEarlierPhaseCommand(huntedNumber: venusaur, catchId: catchId))
    }

    private func startHuntingVenusaur(encounters: Int) {
        huntVenusaur(encounters: encounters)
        let hunted = pokemon.get(number: venusaur)!
        hunted.isBeingHunted = true
        pokemon.save(hunted)
    }

    func test_addEarlierPhase_insertsByDate_addsItsEncounters_andKeepsTheCurrentPhase() {
        startHuntingVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        setVenusaurEncounters(500)
        let ivysaurCatch = logEarlierShiny(ivysaur, encounters: 120, on: makeDay(1))

        addEarlierPhase(ivysaurCatch)

        let hunted = pokemon.get(number: venusaur)!
        let bulbasaurPhase = catches.getAll(number: bulbasaur).first!
        XCTAssertEqual(hunted.phases, [HuntPhase(catchId: ivysaurCatch.rawValue, encounters: 120), HuntPhase(catchId: bulbasaurPhase.id, encounters: 420)])
        XCTAssertEqual(hunted.encounters, 620)
        XCTAssertEqual(hunted.encountersThisPhase, 200)
    }

    func test_addEarlierPhase_ignoresShiniesThatAreAlreadyAPhase() {
        startHuntingVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        let bulbasaurCatch = CatchID(rawValue: catches.getAll(number: bulbasaur).first!.id)

        addEarlierPhase(bulbasaurCatch)

        XCTAssertEqual(pokemon.get(number: venusaur)?.phases.count, 1)
        XCTAssertEqual(pokemon.get(number: venusaur)?.encounters, 300)
    }

    func test_earlierPhaseCandidates_leaveOutShiniesThatAreAlreadyPhases() {
        startHuntingVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        _ = logEarlierShiny(ivysaur, encounters: 120, on: makeDay(1))

        let candidates = GetEarlierPhaseCandidatesHandler(catchRepository: catches, pokemonRepository: pokemon).handle(GetEarlierPhaseCandidatesQuery(huntedNumber: venusaur))

        XCTAssertEqual(candidates.map { $0.number }, [ivysaur])
    }

    func test_huntPhases_encodeAndDecode() {
        let phases = [HuntPhase(catchId: UUID(), encounters: 12), HuntPhase(catchId: UUID(), encounters: 4096)]

        XCTAssertEqual(HuntPhase.decode(HuntPhase.encode(phases)), phases)
        XCTAssertNil(HuntPhase.encode([]))
        XCTAssertEqual(HuntPhase.decode("not-a-phase,also:bad"), [])
    }

    func test_catchPlayback_listsTheCatchWithItsPhases_andTheSavedSettings() throws {
        huntVenusaur(encounters: 300)
        logPhase(found: bulbasaur)
        setVenusaurEncounters(1000)
        log(venusaur, ball: "ultra", on: makeDay(4))
        let store = InMemoryKeyValueStore()
        let target = try XCTUnwrap(catches.getAll(number: venusaur).first)
        let getPlayback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: store, evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))

        let playback = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: target.id))))
        XCTAssertEqual(playback.caught.pokemonName, "Venusaur")
        XCTAssertEqual(playback.caught.encounters, 700)
        XCTAssertEqual(playback.totalEncounters, 1000)
        XCTAssertEqual(playback.phases.map { $0.caught.pokemonName }, ["Bulbasaur"])
        XCTAssertEqual(playback.phases.map { $0.foundAt }, [300])
        XCTAssertEqual(playback.settings, CatchPlaybackSettings())
        XCTAssertEqual(playback.stages.map { $0.name }, ["Venusaur"])

        SaveCatchPlaybackSettingsHandler(catchRepository: catches, keyValueStore: store)
            .handle(SaveCatchPlaybackSettingsCommand(catchId: CatchID(rawValue: target.id), settings: CatchPlaybackSettings(scenery: "beach", weather: "rain", includesPhases: false, style: "rain")))
        XCTAssertEqual(getPlayback.handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: target.id)))?.settings,
                       CatchPlaybackSettings(scenery: "beach", weather: "rain", includesPhases: false, style: "rain"))
    }

    func test_catchPlaybackStyleAndScenery_areSavedPerPokemon_andFallBackToTheOldSharedScenery() throws {
        log(venusaur, ball: "ultra", on: makeDay(4))
        log(bulbasaur, ball: "poke", on: makeDay(5))
        let store = InMemoryKeyValueStore()
        store.setString("forest", forKey: CatchPlaybackKeys.scenery)
        let venusaurId = CatchID(rawValue: try XCTUnwrap(catches.getAll(number: venusaur).first).id)
        let bulbasaurId = CatchID(rawValue: try XCTUnwrap(catches.getAll(number: bulbasaur).first).id)
        let getPlayback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: store, evolutions: Evolutions(evolvesFrom: [-1, -1, -1]))

        SaveCatchPlaybackSettingsHandler(catchRepository: catches, keyValueStore: store)
            .handle(SaveCatchPlaybackSettingsCommand(catchId: venusaurId, settings: CatchPlaybackSettings(scenery: "beach", style: "rain")))

        XCTAssertEqual(getPlayback.handle(GetCatchPlaybackQuery(catchId: venusaurId))?.settings.style, "rain")
        XCTAssertEqual(getPlayback.handle(GetCatchPlaybackQuery(catchId: venusaurId))?.settings.scenery, "beach")
        XCTAssertNil(getPlayback.handle(GetCatchPlaybackQuery(catchId: bulbasaurId))?.settings.style)
        XCTAssertEqual(getPlayback.handle(GetCatchPlaybackQuery(catchId: bulbasaurId))?.settings.scenery, "forest")
    }

    func test_catchPlayback_mixesInThePokemonFoundWhereTheCatchLives_andSuggestsFishingForWaterOnlyCatches() throws {
        for number in [venusaur, bulbasaur] {
            let hunted = pokemon.get(number: number)!
            hunted.game = .Platinum
            pokemon.save(hunted)
        }
        log(venusaur, ball: "ultra", on: makeDay(4))
        log(bulbasaur, ball: "poke", on: makeDay(5))
        let locations = PokemonLocations(locationsByGame: [.Platinum: [
            venusaur: [EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 2, maximumLevel: 4, ratePercent: 25, condition: nil)],
            ivysaur: [EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 2, maximumLevel: 4, ratePercent: 75, condition: nil)],
            bulbasaur: [EncounterLocation(area: "Lake", method: "Old Rod", minimumLevel: 5, maximumLevel: 10, ratePercent: 100, condition: nil)]
        ]])
        let getPlayback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(),
                                                  evolutions: Evolutions(evolvesFrom: [-1, -1, -1]), locations: locations)
        let venusaurPlayback = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: try XCTUnwrap(catches.getAll(number: venusaur).first).id))))
        let bulbasaurPlayback = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: try XCTUnwrap(catches.getAll(number: bulbasaur).first).id))))

        XCTAssertEqual(venusaurPlayback.routeEncounters.count, GetCatchPlaybackHandler.encounterSequenceLength)
        XCTAssertEqual(Array(venusaurPlayback.routeEncounters.prefix(4)).sorted(), [ivysaur, ivysaur, ivysaur, venusaur].sorted())
        XCTAssertFalse(venusaurPlayback.isCaughtByFishing)
        XCTAssertEqual(Set(bulbasaurPlayback.fishingEncounters), [bulbasaur])
        XCTAssertEqual(Set(bulbasaurPlayback.routeEncounters), [bulbasaur])
        XCTAssertTrue(bulbasaurPlayback.isCaughtByFishing)
    }

    func test_catchPlayback_mixesHeadbuttRockSmashAndSurfEncounters_fromTheirOwnTables() throws {
        let hunted = pokemon.get(number: venusaur)!
        hunted.game = .Heartgold
        pokemon.save(hunted)
        log(venusaur, ball: "ultra", on: makeDay(4))
        let locations = PokemonLocations(locationsByGame: [.Heartgold: [
            venusaur: [EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 2, maximumLevel: 4, ratePercent: 25, condition: nil),
                       EncounterLocation(area: "Route 1", method: "Headbutt (normal tree)", minimumLevel: 2, maximumLevel: 4, ratePercent: 40, condition: nil),
                       EncounterLocation(area: "Route 1", method: "Surfing", minimumLevel: 2, maximumLevel: 4, ratePercent: 10, condition: nil)],
            ivysaur: [EncounterLocation(area: "Route 1", method: "Headbutt (normal tree)", minimumLevel: 2, maximumLevel: 4, ratePercent: 60, condition: nil),
                      EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 2, maximumLevel: 4, ratePercent: 75, condition: nil)],
            bulbasaur: [EncounterLocation(area: "Route 1", method: "Surfing", minimumLevel: 2, maximumLevel: 4, ratePercent: 90, condition: nil)]
        ]])
        let store = InMemoryKeyValueStore()
        let getPlayback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: store,
                                                  evolutions: Evolutions(evolvesFrom: [-1, -1, -1]), locations: locations)
        let id = CatchID(rawValue: try XCTUnwrap(catches.getAll(number: venusaur).first).id)

        let playback = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: id)))

        XCTAssertEqual(playback.chosenAreaMethod, .land)
        XCTAssertEqual(Set(playback.headbutt.encounters), [venusaur, ivysaur])
        XCTAssertEqual(playback.headbutt.encounters.filter { $0 == ivysaur }.count, 18)
        XCTAssertEqual(Set(playback.surfing.encounters), [venusaur, bulbasaur])
        XCTAssertTrue(playback.rockSmash.encounters.isEmpty)

        SaveCatchPlaybackSettingsHandler(catchRepository: catches, keyValueStore: store)
            .handle(SaveCatchPlaybackSettingsCommand(catchId: id, settings: CatchPlaybackSettings(encounterArea: "Route 1|Headbutt (normal tree)|")))
        let headbutted = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: id)))

        XCTAssertEqual(headbutted.chosenAreaMethod, .headbutt)
        XCTAssertEqual(headbutted.routeEncounters, headbutted.headbutt.encounters)
    }

    func test_catchPlayback_givesEachPhaseItsOwnBurst_fromTheMethodsMix_orTheRouteMixWithoutOne() throws {
        let hunted = pokemon.get(number: venusaur)!
        hunted.game = .Heartgold
        pokemon.save(hunted)
        log(ivysaur, ball: "poke", on: makeDay(3))
        log(venusaur, ball: "ultra", on: makeDay(4))
        let target = try XCTUnwrap(catches.getAll(number: venusaur).first)
        let phase = try XCTUnwrap(catches.getAll(number: ivysaur).first)
        ChangeCatchPhasesHandler(catchRepository: catches, pokemonRepository: pokemon)
            .handle(ChangeCatchPhasesCommand(catchId: CatchID(rawValue: target.id), change: .link(CatchID(rawValue: phase.id))))
        let locations = PokemonLocations(locationsByGame: [.Heartgold: [
            venusaur: [EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 2, maximumLevel: 4, ratePercent: 100, condition: nil),
                       EncounterLocation(area: "Route 1", method: "Rock Smash", minimumLevel: 2, maximumLevel: 4, ratePercent: 50, condition: nil)],
            bulbasaur: [EncounterLocation(area: "Route 1", method: "Rock Smash", minimumLevel: 2, maximumLevel: 4, ratePercent: 50, condition: nil)]
        ]])
        let getPlayback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(),
                                                  evolutions: Evolutions(evolvesFrom: [-1, -1, -1]), locations: locations)

        let playback = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: target.id))))

        XCTAssertEqual(playback.rockSmash.phaseBursts.count, 1)
        XCTAssertEqual(Set(playback.rockSmash.phaseBursts[0]), [venusaur, bulbasaur])
        XCTAssertEqual(Set(playback.headbutt.phaseBursts[0]), [venusaur])
        XCTAssertEqual(playback.headbutt.phaseBursts[0].count, PhaseBurst.calculateSize(encountersSincePreviousFind: playback.phases[0].foundAt ?? 0))
    }

    func test_catchPlayback_ofAGiftPokemon_namesWhereItWasGiven() throws {
        let hunted = pokemon.get(number: venusaur)!
        hunted.game = .Heartgold
        pokemon.save(hunted)
        log(venusaur, ball: "poke", on: makeDay(4))
        let locations = PokemonLocations(locationsByGame: [.Heartgold: [
            venusaur: [EncounterLocation(area: "Goldenrod Game Corner", method: "Gift", minimumLevel: 15, maximumLevel: 15, ratePercent: 100, condition: nil)]
        ]])
        let getPlayback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(),
                                                  evolutions: Evolutions(evolvesFrom: [-1, -1, -1]), locations: locations)

        let playback = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: try XCTUnwrap(catches.getAll(number: venusaur).first).id))))

        XCTAssertEqual(playback.giftArea, "Goldenrod Game Corner")
        XCTAssertTrue(playback.encounterAreas.isEmpty)
    }

    func test_catchPlaybackEncounterAreaAndTechnique_areSavedPerCatch() throws {
        let hunted = pokemon.get(number: venusaur)!
        hunted.game = .Platinum
        pokemon.save(hunted)
        log(venusaur, ball: "ultra", on: makeDay(4))
        log(venusaur, ball: "poke", on: makeDay(5))
        let ids = catches.getAll(number: venusaur).map { CatchID(rawValue: $0.id) }
        let repelled = EncounterLocation.RepelTrick(leadLevel: 6, ratePercent: 100)
        let locations = PokemonLocations(locationsByGame: [.Platinum: [
            venusaur: [EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 2, maximumLevel: 4, ratePercent: 25, condition: nil),
                       EncounterLocation(area: "Route 2", method: "Grass or cave", minimumLevel: 6, maximumLevel: 6, ratePercent: 20, condition: nil, repelTrick: repelled)],
            ivysaur: [EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 2, maximumLevel: 4, ratePercent: 75, condition: nil),
                      EncounterLocation(area: "Route 2", method: "Grass or cave", minimumLevel: 2, maximumLevel: 4, ratePercent: 80, condition: nil)]
        ]])
        let store = InMemoryKeyValueStore()
        let getPlayback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: store,
                                                  evolutions: Evolutions(evolvesFrom: [-1, -1, -1]), locations: locations)
        let route2 = "Route 2|Grass or cave|"

        SaveCatchPlaybackSettingsHandler(catchRepository: catches, keyValueStore: store)
            .handle(SaveCatchPlaybackSettingsCommand(catchId: ids[0], settings: CatchPlaybackSettings(encounterArea: route2, technique: "repel")))
        let chosen = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: ids[0])))
        let other = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: ids[1])))

        XCTAssertEqual(chosen.settings.encounterArea, route2)
        XCTAssertEqual(chosen.settings.technique, "repel")
        XCTAssertEqual(Set(chosen.routeEncounters), [venusaur])
        XCTAssertEqual(chosen.encounterAreas.map { $0.id }, ["Route 1|Grass or cave|", route2])
        XCTAssertEqual(chosen.encounterAreas[1].techniques, [EncounterArea.TechniqueOption(technique: .repel, ratePercent: 100, leadLevel: 6)])
        XCTAssertEqual(other.settings.encounterArea, "Route 1|Grass or cave|")
        XCTAssertNil(other.settings.technique)
        XCTAssertEqual(Set(other.routeEncounters), [venusaur, ivysaur])
    }

    func test_catchPlayback_ofAnEvolvedCatch_startsAtTheStageItWasCaughtAs() throws {
        log(bulbasaur, ball: "poke", on: makeDay(2))
        let caught = try XCTUnwrap(catches.getAll(number: bulbasaur).first)
        let evolutions = Evolutions(evolvesFrom: [-1, 0, 1])
        let evolve = EvolveCatchHandler(catchRepository: catches, pokemonRepository: pokemon, evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))
        try evolve.handle(EvolveCatchCommand(catchId: CatchID(rawValue: caught.id), targetNumber: ivysaur))
        try evolve.handle(EvolveCatchCommand(catchId: CatchID(rawValue: caught.id), targetNumber: venusaur))

        let methods = EvolutionMethods(methodsByNumber: [ivysaur: EvolutionMethod(kind: .level, level: 16),
                                                         venusaur: EvolutionMethod(kind: .item, item: EvolutionItem(id: "leaf-stone", name: "Leaf Stone"), timeOfDay: "day")])
        let playback = try XCTUnwrap(GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(), evolutions: evolutions,
                                                             evolutionMethods: methods)
            .handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: caught.id))))
        XCTAssertEqual(playback.stages.map { $0.name }, ["Bulbasaur", "Ivysaur", "Venusaur"])
        XCTAssertEqual(playback.evolutions, [
            CatchPlayback.Evolution(kind: .level, level: 16, itemId: nil, itemName: nil, timeOfDay: nil, detail: nil),
            CatchPlayback.Evolution(kind: .item, level: nil, itemId: "leaf-stone", itemName: "Leaf Stone", timeOfDay: "day", detail: nil)
        ])
    }

    func test_caughtAs_marksAnEarlierStage_andCanBeReset() throws {
        log(venusaur, ball: "poke", on: makeDay(2))
        let caught = try XCTUnwrap(catches.getAll(number: venusaur).first)
        let id = CatchID(rawValue: caught.id)
        let evolutions = Evolutions(evolvesFrom: [-1, 0, 1])
        let getDetails = { GetCatchDetailsHandler(catchRepository: self.catches, pokemonRepository: self.pokemon, evolutions: evolutions).handle(GetCatchDetailsQuery(catchId: id)) }
        let update = UpdateCatchHandler(catchRepository: catches, pokemonRepository: pokemon)

        XCTAssertEqual(getDetails()?.earlierStages.map { $0.name }, ["Bulbasaur", "Ivysaur"])
        try update.handle(UpdateCatchCommand(catchId: id, change: .caughtAs(bulbasaur)))
        XCTAssertEqual(getDetails()?.evolvedFromName, "Bulbasaur")
        let playback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(), evolutions: evolutions)
            .handle(GetCatchPlaybackQuery(catchId: id))
        XCTAssertEqual(playback?.stages.map { $0.name }, ["Bulbasaur", "Ivysaur", "Venusaur"])

        try update.handle(UpdateCatchCommand(catchId: id, change: .caughtAs(venusaur)))
        XCTAssertNil(getDetails()?.evolvedFromName)
    }

    func test_catchPlayback_addsPhasesFromAnEarlierHunt_toTheTotal() throws {
        let target = Catch(number: venusaur, caughtBall: "ultra", game: .Platinum, huntMethod: .Encounters, encounters: 1000, isShinyCharmActive: false, caughtDate: makeDay(9))
        target.encounterTotalAtFind = 5000
        let duringHunt = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 300, isShinyCharmActive: false, caughtDate: makeDay(6))
        duringHunt.encounterTotalAtFind = 4300
        let earlierHunt = Catch(number: ivysaur, caughtBall: "great", game: .Platinum, huntMethod: .Encounters, encounters: 400, isShinyCharmActive: false, caughtDate: makeDay(2))
        earlierHunt.encounterTotalAtFind = 2000
        target.legacyPhaseCatchIds = [duringHunt.id, earlierHunt.id]
        target.convertLegacyPhases(using: [duringHunt.id: duringHunt, earlierHunt.id: earlierHunt])
        [target, duringHunt, earlierHunt].forEach { catches.insert($0) }
        XCTAssertEqual(target.phases, [CatchPhase(catchId: duringHunt.id, foundAt: 300), CatchPhase(catchId: earlierHunt.id, foundAt: nil)])
        XCTAssertFalse(target.hasLegacyPhases)

        let playback = try XCTUnwrap(GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(),
                                                             evolutions: Evolutions(evolvesFrom: [-1, 0, 1])).handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: target.id))))

        XCTAssertEqual(playback.totalEncounters, 1400)
        XCTAssertEqual(playback.phases.map { $0.caught.pokemonName }, ["Ivysaur", "Bulbasaur"])
        XCTAssertEqual(playback.phases.map { $0.foundAt }, [400, 700])
    }

    func test_catchPlayback_ofOldPhases_whereTheTargetWasCountedFromTheLatestPhase_spreadsThePhasesAndCountsThem() throws {
        let target = Catch(number: venusaur, caughtBall: "ultra", game: .Platinum, huntMethod: .Encounters, encounters: 200, isShinyCharmActive: false, caughtDate: makeDay(9))
        let firstPhase = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 300, isShinyCharmActive: false, caughtDate: makeDay(3))
        let secondPhase = Catch(number: ivysaur, caughtBall: "great", game: .Platinum, huntMethod: .Encounters, encounters: 450, isShinyCharmActive: false, caughtDate: makeDay(6))
        target.legacyPhaseCatchIds = [firstPhase.id, secondPhase.id]
        target.convertLegacyPhases(using: [firstPhase.id: firstPhase, secondPhase.id: secondPhase])
        [target, firstPhase, secondPhase].forEach { catches.insert($0) }

        let playback = try XCTUnwrap(GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(),
                                                             evolutions: Evolutions(evolvesFrom: [-1, 0, 1])).handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: target.id))))

        XCTAssertEqual(playback.totalEncounters, 950)
        XCTAssertEqual(playback.phases.map { $0.foundAt }, [300, 750])
        XCTAssertEqual(getPhases(.caught(CatchID(rawValue: target.id)))?.tallyEncounters, 950)
    }

    func test_catchPlayback_givesTheChanceOfFindingTheShinySooner_atTheCatchOdds() throws {
        let fullOdds = Catch(number: venusaur, caughtBall: "ultra", game: .Platinum, huntMethod: .Encounters, encounters: 1000, isShinyCharmActive: false, caughtDate: makeDay(9))
        let chained = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Pokeradar, encounters: 40, isShinyCharmActive: false, caughtDate: makeDay(3))
        [fullOdds, chained].forEach { catches.insert($0) }
        let getPlayback = GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(), evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))

        let chance = try XCTUnwrap(getPlayback.handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: fullOdds.id)))?.chanceOfFindingSooner)
        XCTAssertEqual(chance, 11.5, accuracy: 0.05)
        XCTAssertNil(getPlayback.handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: chained.id)))?.chanceOfFindingSooner)
    }

    func test_catchPlayback_countsACatchLinkedAsAPhaseAfterwards_evenIfFoundDuringTheHunt() throws {
        let target = Catch(number: venusaur, caughtBall: "ultra", game: .Platinum, huntMethod: .Encounters, encounters: 1000, isShinyCharmActive: false, caughtDate: makeDay(9))
        target.encounterTotalAtFind = 5000
        let foundDuringHunt = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 250, isShinyCharmActive: false, caughtDate: makeDay(6))
        foundDuringHunt.encounterTotalAtFind = 4500
        [target, foundDuringHunt].forEach { catches.insert($0) }
        ChangeCatchPhasesHandler(catchRepository: catches, pokemonRepository: pokemon)
            .handle(ChangeCatchPhasesCommand(catchId: CatchID(rawValue: target.id), change: .link(CatchID(rawValue: foundDuringHunt.id))))

        let playback = try XCTUnwrap(GetCatchPlaybackHandler(catchRepository: catches, pokemonRepository: pokemon, keyValueStore: InMemoryKeyValueStore(),
                                                             evolutions: Evolutions(evolvesFrom: [-1, 0, 1])).handle(GetCatchPlaybackQuery(catchId: CatchID(rawValue: target.id))))

        XCTAssertEqual(playback.totalEncounters, 1250)
        XCTAssertEqual(getPhases(.caught(CatchID(rawValue: target.id)))?.tallyEncounters, 1250)
    }

    func test_prepareData_convertsLinksStoredTheOldWay_onlyOnce() throws {
        let target = Catch(number: venusaur, caughtBall: "ultra", game: .Platinum, huntMethod: .Encounters, encounters: 1000, isShinyCharmActive: false, caughtDate: makeDay(9))
        let linked = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 250, isShinyCharmActive: false, caughtDate: makeDay(6))
        let logged = Catch(number: ivysaur, caughtBall: "great", game: .Platinum, huntMethod: .Encounters, encounters: 300, isShinyCharmActive: false, caughtDate: makeDay(4))
        target.legacyPhaseCatchIds = [linked.id, logged.id]
        target.legacyLinkedPhaseCatchIds = [linked.id]
        [target, linked, logged].forEach { catches.insert($0) }
        let resources = StubResourceLoader()
        resources.textResources["allGens"] = ["Bulbasaur", "Ivysaur", "Venusaur"]
        let prepare = PrepareDataHandler(pokemonRepository: pokemon, catchRepository: catches, moveRepository: InMemoryMoveRepository(),
                                         resourceLoader: resources, keyValueStore: InMemoryKeyValueStore(), evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))

        prepare.handle(PrepareDataCommand())
        prepare.handle(PrepareDataCommand())

        let converted = try XCTUnwrap(catches.get(id: target.id))
        XCTAssertEqual(converted.phases, [CatchPhase(catchId: linked.id, foundAt: nil), CatchPhase(catchId: logged.id, foundAt: 300)])
        XCTAssertFalse(converted.hasLegacyPhases)
    }

    func test_prepareData_keepsOnlyTheFinalPhaseOnCatchesThatHeldTheWholeHunt_onlyOnce() throws {
        let firstPhase = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 2784, isShinyCharmActive: false, caughtDate: makeDay(2))
        let latestPhase = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 2860, isShinyCharmActive: false, caughtDate: makeDay(8))
        latestPhase.encounterTotalAtFind = 60_595
        let heldWholeHunt = Catch(number: venusaur, caughtBall: "ultra", game: .Platinum, huntMethod: .Encounters, encounters: 91_121, isShinyCharmActive: false, caughtDate: makeDay(9))
        heldWholeHunt.encounterTotalAtFind = 66_713
        heldWholeHunt.phases = [CatchPhase(catchId: firstPhase.id, foundAt: 2784), CatchPhase(catchId: latestPhase.id, foundAt: 85_003)]
        let heldFinalPhase = Catch(number: ivysaur, caughtBall: "great", game: .Platinum, huntMethod: .Encounters, encounters: 200, isShinyCharmActive: false, caughtDate: makeDay(8))
        heldFinalPhase.phases = [CatchPhase(catchId: firstPhase.id, foundAt: 750)]
        let linkedByHand = Catch(number: ivysaur, caughtBall: "great", game: .Platinum, huntMethod: .Encounters, encounters: 5894, isShinyCharmActive: false, caughtDate: makeDay(7))
        linkedByHand.phases = [CatchPhase(catchId: firstPhase.id, foundAt: 2414)]
        let separateHuntsOnly = Catch(number: bulbasaur, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 500, isShinyCharmActive: false, caughtDate: makeDay(7))
        separateHuntsOnly.phases = [CatchPhase(catchId: firstPhase.id, foundAt: nil)]
        [firstPhase, latestPhase, heldWholeHunt, heldFinalPhase, linkedByHand, separateHuntsOnly].forEach { catches.insert($0) }
        _ = catches.save()
        let resources = StubResourceLoader()
        resources.textResources["allGens"] = ["Bulbasaur", "Ivysaur", "Venusaur"]
        let prepare = PrepareDataHandler(pokemonRepository: pokemon, catchRepository: catches, moveRepository: InMemoryMoveRepository(),
                                         resourceLoader: resources, keyValueStore: InMemoryKeyValueStore(), evolutions: Evolutions(evolvesFrom: [-1, 0, 1]))

        prepare.handle(PrepareDataCommand())
        prepare.handle(PrepareDataCommand())

        XCTAssertEqual(catches.get(id: heldWholeHunt.id)?.encounters, 6118)
        XCTAssertEqual(catches.get(id: heldFinalPhase.id)?.encounters, 200)
        XCTAssertEqual(catches.get(id: linkedByHand.id)?.encounters, 5894)
        XCTAssertEqual(catches.get(id: separateHuntsOnly.id)?.encounters, 500)
        XCTAssertEqual(getPhases(.caught(CatchID(rawValue: heldWholeHunt.id)))?.tallyEncounters, 85_003 + 6118)
    }

    func test_prepareData_onAFreshInstall_hasNoCatchesToSeparate_andNeverSeparatesLaterOnes() {
        let store = InMemoryKeyValueStore()
        let resources = StubResourceLoader()
        resources.textResources["allGens"] = ["Bulbasaur"]

        PrepareDataHandler(pokemonRepository: InMemoryPokemonRepository(names: []), catchRepository: InMemoryCatchRepository(), moveRepository: InMemoryMoveRepository(),
                           resourceLoader: resources, keyValueStore: store, evolutions: Evolutions(evolvesFrom: [-1])).handle(PrepareDataCommand())

        XCTAssertTrue(store.getBool(forKey: PrepareDataHandler.finalPhaseEncountersSeparatedKey))
    }

    func test_bundledEvolutionMethods_knowItemsTradesFriendshipAndLevels() {
        let methods = EvolutionMethodsLoader.load(from: BundleResourceLoader(bundle: Bundle(for: AppContainer.self)))

        XCTAssertEqual(methods.findMethod(evolvingInto: 134), EvolutionMethod(kind: .item, item: EvolutionItem(id: "thunder-stone", name: "Thunder Stone")), "Jolteon")
        XCTAssertEqual(methods.findMethod(evolvingInto: 93)?.kind, .trade, "Gengar")
        XCTAssertEqual(methods.findMethod(evolvingInto: 195), EvolutionMethod(kind: .friendship, timeOfDay: "day"), "Espeon")
        XCTAssertEqual(methods.findMethod(evolvingInto: 1), EvolutionMethod(kind: .level, level: 16), "Ivysaur")
        XCTAssertEqual(methods.findMethod(evolvingInto: 471)?.item?.id, "razor-fang", "Gliscor")
        XCTAssertNil(methods.findMethod(evolvingInto: 0), "Bulbasaur doesn't evolve from anything")
    }
}
