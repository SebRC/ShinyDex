import XCTest
@testable import ShinyDex

final class RecordingBackupRepository: BackupRepository {
    private(set) var restored: Backup?
    var failsToRestore = false

    func replaceAll(with backup: Backup) throws {
        guard !failsToRestore else { throw BackupRestoreError.saveFailed }
        restored = backup
    }
}

final class BackupHandlerTests: XCTestCase {
    private var pokemon: InMemoryPokemonRepository!
    private var catches: InMemoryCatchRepository!
    private var hunts: InMemoryHuntRepository!
    private var journeys: InMemoryJourneyRepository!
    private var bingoBoards: InMemoryBingoBoardRepository!
    private var moves: InMemoryMoveRepository!
    private var ledgers: InMemoryEncounterLedgerRepository!
    private var goals: InMemoryYearlyGoalRepository!
    private var days: InMemoryDailyEncountersRepository!
    private var teams: InMemoryTeamRepository!
    private var photos: InMemoryPhotoRepository!
    private var unownChallenges: InMemoryUnownChallengeRepository!
    private var saveFiles: InMemorySaveFileRepository!
    private var placements: InMemoryCatchPlacementRepository!
    private var backups: RecordingBackupRepository!
    private var settings: InMemoryKeyValueStore!
    private var appliedRounds: InMemoryAppliedRoundEventsRepository!
    private let exportDate = DateComponents(calendar: Calendar(identifier: .gregorian), timeZone: TimeZone(identifier: "UTC"), year: 2026, month: 11, day: 20, hour: 9, minute: 15, second: 30).date!

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: ["Bulbasaur", "Ivysaur", "Venusaur", "Charmander"])
        catches = InMemoryCatchRepository()
        hunts = InMemoryHuntRepository()
        journeys = InMemoryJourneyRepository()
        bingoBoards = InMemoryBingoBoardRepository()
        moves = InMemoryMoveRepository()
        ledgers = InMemoryEncounterLedgerRepository()
        goals = InMemoryYearlyGoalRepository()
        teams = InMemoryTeamRepository()
        photos = InMemoryPhotoRepository()
        unownChallenges = InMemoryUnownChallengeRepository()
        saveFiles = InMemorySaveFileRepository()
        placements = InMemoryCatchPlacementRepository()
        days = InMemoryDailyEncountersRepository()
        backups = RecordingBackupRepository()
        settings = InMemoryKeyValueStore()
        appliedRounds = InMemoryAppliedRoundEventsRepository()
    }

    private func switchToOtherDevice() {
        settings = InMemoryKeyValueStore()
        appliedRounds = InMemoryAppliedRoundEventsRepository()
    }

    // MARK: Settings

    func testCopiesEverySettingThatBelongsToTheCollection() throws {
        let catchId = CatchID(rawValue: UUID())
        let journeyId = JourneyID(rawValue: UUID())
        let texts = [
            TrainingPlanKeys.makeSpreadKey(for: catchId), TrainingPlanKeys.makeCustomTargetsKey(for: catchId),
            EffortBattleKeys.makeOpponentKey(for: catchId), EffortBattleKeys.makeItemKey(for: catchId),
            CatchPlaybackKeys.scenery, CatchPlaybackKeys.weather, CatchPlaybackKeys.makeSceneryKey(for: 25), CatchPlaybackKeys.makeStyleKey(for: 25),
            CatchPlaybackKeys.makeEncounterAreaKey(for: catchId), CatchPlaybackKeys.makeTechniqueKey(for: catchId),
            JourneyPlaybackKeys.makeGameKey(for: journeyId), JourneyPlaybackKeys.makeSceneryKey(for: journeyId), JourneyPlaybackKeys.makeWeatherKey(for: journeyId),
            HuntingScopeKeys.mode, HuntingScopeKeys.generation, SafariZoneKeys.plan, CatchRateKeys.preferredBall
        ]
        let flags = [
            EffortBattleKeys.makePokerusKey(for: catchId), CatchPlaybackKeys.excludesPhases,
            JourneyPlaybackKeys.isPlayerFemale, JourneyPlaybackKeys.hasChangedSettings,
            JourneyPlaybackKeys.makeHidesCrownKey(for: journeyId), JourneyPlaybackKeys.makeExcludesPhasesKey(for: journeyId),
            HuntingScopeKeys.isFullOddsOnly, HuntSuggestionKeys.usesBestOdds,
            ClaimNewAchievementsHandler.hasClaimedExistingKey, ClaimNewAchievementsHandler.makeClaimKey(for: .firstSparkle, tier: 1)
        ]
        texts.forEach { settings.setString("value of \($0)", forKey: $0) }
        flags.forEach { settings.set(true, forKey: $0) }
        let data = try export().data
        switchToOtherDevice()

        try restore(data)

        texts.forEach { XCTAssertEqual(settings.getString(forKey: $0), "value of \($0)") }
        flags.forEach { XCTAssertTrue(settings.getBool(forKey: $0), $0) }
    }

    func testKeepsDeviceSettingsOutOfTheBackup() throws {
        settings.setString("Mac mini", forKey: DeviceCopyKeys.lastCopyDeviceName)
        settings.set(true, forKey: AutomaticBackupKeys.lastBackupFailed)
        settings.set(true, forKey: PrepareDataHandler.catchBackfillCompletedKey)
        let data = try export().data
        switchToOtherDevice()

        try restore(data)

        XCTAssertTrue(settings.getAllSettings().isEmpty)
    }

    func testRestoreClearsSettingsTheBackupDoesNotHave() throws {
        let data = try export().data
        let spreadKey = TrainingPlanKeys.makeSpreadKey(for: CatchID(rawValue: UUID()))
        settings.setString("wall", forKey: spreadKey)
        settings.set(true, forKey: HuntingScopeKeys.isFullOddsOnly)
        settings.setString("Mac mini", forKey: DeviceCopyKeys.lastCopyDeviceName)

        try restore(data)

        XCTAssertNil(settings.getString(forKey: spreadKey))
        XCTAssertFalse(settings.getBool(forKey: HuntingScopeKeys.isFullOddsOnly))
        XCTAssertEqual(settings.getString(forKey: DeviceCopyKeys.lastCopyDeviceName), "Mac mini")
    }

    func testBackupFromBeforeSettingsWereIncludedKeepsCurrentOnes() throws {
        var document = try BackupDocument.decode(from: try export().data)
        document.settings = nil
        document.appliedRoundEvents = nil
        settings.setString("plan", forKey: SafariZoneKeys.plan)
        let applied = AppliedRoundEvents(events: [AppliedRoundEvent(id: UUID(), appliedDate: exportDate)])
        appliedRounds.save(applied)

        try restore(try document.encode())

        XCTAssertEqual(settings.getString(forKey: SafariZoneKeys.plan), "plan")
        XCTAssertEqual(appliedRounds.get(), applied)
    }

    func testFailedRestoreKeepsCurrentSettings() throws {
        let data = try export().data
        settings.setString("plan", forKey: SafariZoneKeys.plan)
        backups.failsToRestore = true

        XCTAssertThrowsError(try restore(data))

        XCTAssertEqual(settings.getString(forKey: SafariZoneKeys.plan), "plan")
    }

    func testCopiesAppliedSaveSyncRoundsSoTheyAreNotCountedTwice() throws {
        let applied = AppliedRoundEvents(events: [AppliedRoundEvent(id: UUID(), appliedDate: exportDate)])
        appliedRounds.save(applied)
        let data = try export().data
        switchToOtherDevice()

        try restore(data)

        XCTAssertEqual(appliedRounds.get(), applied)
    }

    func testUserDefaultsSettingsKeepFlagsAndTextsApart() throws {
        let suiteName = "BackupHandlerTests"
        let userDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { userDefaults.removePersistentDomain(forName: suiteName) }
        let store = UserDefaultsStore(userDefaults: userDefaults)
        store.set(true, forKey: "flag")
        store.setString("1", forKey: "text")
        store.set(exportDate, forKey: "date")

        XCTAssertEqual(store.getAllSettings()["flag"], .flag(true))
        XCTAssertEqual(store.getAllSettings()["text"], .text("1"))
        XCTAssertNil(store.getAllSettings()["date"])
    }

    private func export() throws -> BackupFile {
        return try ExportBackupHandler(pokemonRepository: pokemon, catchRepository: catches, huntRepository: hunts, journeyRepository: journeys,
                                       bingoBoardRepository: bingoBoards, moveRepository: moves, ledgerRepository: ledgers,
                                       yearlyGoalRepository: goals, dailyEncountersRepository: days, teamRepository: teams, saveFileRepository: saveFiles, catchPlacementRepository: placements, photoRepository: photos, unownChallengeRepository: unownChallenges,
                                       appliedRoundEventsRepository: appliedRounds, keyValueStore: settings, makeCurrentDate: { self.exportDate })
            .handle(ExportBackupQuery())
    }

    private func restore(_ data: Data) throws {
        try RestoreBackupHandler(backupRepository: backups, pokemonRepository: pokemon, appliedRoundEventsRepository: appliedRounds, keyValueStore: settings).handle(RestoreBackupCommand(data: data))
    }

    private func makeFullCatch() -> Catch {
        let caught = Catch(number: 1, caughtBall: "ultra", game: .Scarlet, huntMethod: .Masuda, encounters: 1234, isShinyCharmActive: true, caughtDate: exportDate, isFailed: false)
        caught.evs = EffortValues(encoded: "4,252,0,0,0,252")
        caught.evolvedFrom = 0
        caught.nickname = "Leafy"
        caught.gender = .female
        caught.nature = .timid
        caught.ability = "keen-eye"
        caught.moves = [57, 85]
        caught.level = 64
        caught.ivs = IndividualValues(encoded: "31,,31,0,31,31")
        caught.formId = "east"
        caught.encounterTotalAtFind = 900
        caught.phases = [CatchPhase(catchId: UUID(uuidString: "6B2D4A10-0000-4000-8000-000000000003")!, foundAt: 120),
                         CatchPhase(catchId: UUID(uuidString: "6B2D4A10-0000-4000-8000-000000000004")!, foundAt: nil)]
        return caught
    }

    private func seedEverything() -> (caught: Catch, hunt: Hunt, journey: Journey, board: BingoBoard) {
        let caught = makeFullCatch()
        catches.insert(caught)
        catches.insert(Catch(number: 3, caughtBall: CatchRules.noBall, game: .Red, huntMethod: .Encounters, encounters: 50, isShinyCharmActive: false, caughtDate: nil, isFailed: true))
        catches.save()
        let hunt = Hunt(name: "Grass", indexes: [0, 2], priority: 1, isCollapsed: true)
        hunts.save(hunt)
        let journey = Journey(name: "Kanto", priority: 0, numbers: [0, 3])
        journey.entries[0].catchId = caught.id
        journey.entries[1].phaseCatchIds = [UUID()]
        journey.entries[1].formId = "alola"
        journey.game = .Platinum
        journeys.save(journey)
        let board = BingoBoard(name: "Starters", priority: 0, size: .three, numbers: [0, 3])
        board.link(caught.id, at: 0)
        board.setForm("galar", at: 1)
        bingoBoards.save(board)
        moves.insert(ActiveMoves(moves: [ActiveMove(name: "False Swipe", maxPP: 64, remainingPP: 12, type: "Normal")], pressureActive: true))
        ledgers.save(EncounterLedger(total: 1500, trackedSince: exportDate))
        goals.save(YearlyGoal(year: 2025, target: 12))
        goals.save(YearlyGoal(year: 2026, target: 30))
        teams.save(Team(name: "Doubles", memberIds: [caught.id], createdDate: exportDate))
        photos.save(Photo(spotId: 23, takenDate: exportDate, playerTile: PhotoTile(column: 0, row: 0), members: [PhotoMember(catchId: caught.id, tile: PhotoTile(column: 1, row: -1))]))
        unownChallenges.save(UnownChallenge(createdDate: exportDate, letter: .question, unownCatchId: UUID(), targetNumber: 1, targetCatchId: caught.id))
        unownChallenges.save(UnownChallenge(createdDate: exportDate.addingTimeInterval(86_400)))
        let platinum = SaveFile(game: .Platinum, label: "Main file", trainerName: "Dawn", trainerId: 12345, language: .english, trainerGender: .girl, isFavourite: true,
                                completedMilestones: ["coal-badge": exportDate, "champion": exportDate.addingTimeInterval(86_400)],
                                undatedMilestoneIds: ["star-platinum-flag-in-the-underground"], ground: .caveFloor, weather: .fireflies,
                                timeOfDay: .dusk,
                                createdDate: exportDate)
        let pearl = SaveFile(game: .Pearl, createdDate: exportDate)
        saveFiles.save(platinum)
        saveFiles.save(pearl)
        placements.save(CatchPlacement(catchId: caught.id, saveFileId: platinum.id, kind: .caught, date: exportDate))
        placements.save(CatchPlacement(catchId: caught.id, saveFileId: pearl.id, kind: .moved, date: exportDate))
        days.save(DailyEncounters(day: EncounterDay(year: 2026, month: 11, day: 19), count: 120))
        days.save(DailyEncounters(day: EncounterDay(year: 2026, month: 11, day: 20), count: 45, countsByPokemon: [2: 30, 150: 15]))
        let venusaur = pokemon.get(number: 2)!
        venusaur.encounters = 4321
        venusaur.isBeingHunted = true
        venusaur.game = .Sword
        venusaur.generation = 8
        venusaur.huntMethod = .Masuda
        venusaur.isShinyCharmActive = true
        venusaur.shinyOdds = 512
        venusaur.increment = 5
        venusaur.phases = [HuntPhase(catchId: caught.id, encounters: 1234)]
        pokemon.save(venusaur)
        return (caught, hunt, journey, board)
    }

    // MARK: Export

    func test_export_namesTheFileAfterTheExportDate() throws {
        XCTAssertEqual(try export().fileName, "ShinyDex Backup 2026-11-20.json")
    }

    func test_export_writesTheCurrentFormatVersion() throws {
        let json = try JSONSerialization.jsonObject(with: try export().data) as? [String: Any]

        XCTAssertEqual(json?["formatVersion"] as? Int, BackupDocument.currentFormatVersion)
    }

    func test_export_thenRestore_handsEveryRecordBackUnchanged() throws {
        let seeded = seedEverything()
        let file = try export()

        try restore(file.data)

        let backup = try XCTUnwrap(backups.restored)
        XCTAssertEqual(backup.catches.count, 2)
        let caught = try XCTUnwrap(backup.catches.first { $0.id == seeded.caught.id })
        XCTAssertEqual(caught.number, 1)
        XCTAssertEqual(caught.caughtBall, "ultra")
        XCTAssertEqual(caught.game, .Scarlet)
        XCTAssertEqual(caught.huntMethod, .Masuda)
        XCTAssertEqual(caught.encounters, 1234)
        XCTAssertTrue(caught.isShinyCharmActive)
        XCTAssertEqual(caught.caughtDate, exportDate)
        XCTAssertFalse(caught.isFailed)
        XCTAssertEqual(caught.evs, seeded.caught.evs)
        XCTAssertEqual(caught.evolvedFrom, 0)
        XCTAssertEqual(caught.nickname, "Leafy")
        XCTAssertEqual(caught.gender, .female)
        XCTAssertEqual(caught.nature, .timid)
        XCTAssertEqual(caught.ability, "keen-eye")
        XCTAssertEqual(caught.moves, [57, 85])
        XCTAssertEqual(caught.level, 64)
        XCTAssertEqual(caught.ivs, seeded.caught.ivs)
        XCTAssertEqual(caught.formId, "east")
        XCTAssertEqual(caught.encounterTotalAtFind, 900)
        XCTAssertEqual(caught.phases, seeded.caught.phases)
        XCTAssertTrue(try XCTUnwrap(backup.catches.first { $0.id != seeded.caught.id }).isFailed)

        let hunt = try XCTUnwrap(backup.hunts.first)
        XCTAssertEqual(hunt.id, seeded.hunt.id)
        XCTAssertEqual(hunt.name, "Grass")
        XCTAssertEqual(hunt.indexes, [0, 2])
        XCTAssertEqual(hunt.priority, 1)
        XCTAssertTrue(hunt.isCollapsed)

        let journey = try XCTUnwrap(backup.journeys.first)
        XCTAssertEqual(journey.id, seeded.journey.id)
        XCTAssertEqual(journey.name, "Kanto")
        XCTAssertEqual(journey.createdDate.timeIntervalSince1970, seeded.journey.createdDate.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(journey.entries, seeded.journey.entries)
        XCTAssertEqual(journey.game, .Platinum)

        let board = try XCTUnwrap(backup.bingoBoards.first)
        XCTAssertEqual(board.id, seeded.board.id)
        XCTAssertEqual(board.size, .three)
        XCTAssertEqual(board.cells, seeded.board.cells)

        let activeMoves = try XCTUnwrap(backup.activeMoves)
        XCTAssertTrue(activeMoves.pressureActive)
        XCTAssertEqual(activeMoves.moves.map { $0.name }, ["False Swipe"])
        XCTAssertEqual(activeMoves.moves.first?.remainingPP, 12)

        let ledger = try XCTUnwrap(backup.encounterLedger)
        XCTAssertEqual(ledger.total, 1500)
        XCTAssertEqual(ledger.trackedSince, exportDate)
        XCTAssertEqual(backup.yearlyGoals, [YearlyGoal(year: 2025, target: 12), YearlyGoal(year: 2026, target: 30)])
        XCTAssertEqual(backup.teams, teams.getAll())
        XCTAssertEqual(backup.photos, photos.getAll())
        XCTAssertEqual(backup.unownChallenges, unownChallenges.getAll())
        XCTAssertEqual(backup.saveFiles, saveFiles.getAll())
        XCTAssertEqual(backup.catchPlacements, placements.getAll())
        XCTAssertEqual(backup.dailyEncounters, [DailyEncounters(day: EncounterDay(year: 2026, month: 11, day: 19), count: 120),
                                                DailyEncounters(day: EncounterDay(year: 2026, month: 11, day: 20), count: 45, countsByPokemon: [2: 30, 150: 15])])
    }

    func test_restore_ofABackupFromBeforeStreaksAndGoals_leavesThemAlone() throws {
        _ = seedEverything()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: try export().data) as? [String: Any])
        json["encounterLedger"] = nil
        json["yearlyGoals"] = nil
        json["dailyEncounters"] = nil
        json["teams"] = nil
        json["photos"] = nil
        json["unownChallenges"] = nil
        json["saveFiles"] = nil
        json["catchPlacements"] = nil
        json["catches"] = (json["catches"] as? [[String: Any]])?.map { record in
            var record = record
            record["encounterTotalAtFind"] = nil
            return record
        }

        try restore(try JSONSerialization.data(withJSONObject: json))

        let backup = try XCTUnwrap(backups.restored)
        XCTAssertNil(backup.encounterLedger, "A missing ledger keeps the current one")
        XCTAssertNil(backup.yearlyGoals, "Missing goals keep the current ones")
        XCTAssertNil(backup.dailyEncounters, "Missing daily encounters keep the current ones")
        XCTAssertNil(backup.teams, "Missing teams keep the current ones")
        XCTAssertNil(backup.photos, "Missing photos keep the current ones")
        XCTAssertNil(backup.unownChallenges, "Missing Unown challenges keep the current ones")
        XCTAssertNil(backup.saveFiles, "Missing save files keep the current ones")
        XCTAssertNil(backup.catchPlacements, "Missing placements keep the current ones")
        XCTAssertTrue(backup.catches.allSatisfy { $0.encounterTotalAtFind == nil })
    }

    func test_restore_ofSaveFilesFromBeforeProgress_startsThemWithNoMilestones() throws {
        _ = seedEverything()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: try export().data) as? [String: Any])
        json["saveFiles"] = (json["saveFiles"] as? [[String: Any]])?.map { record in
            var record = record
            record["completedMilestones"] = nil
            record["undatedMilestones"] = nil
            return record
        }

        try restore(try JSONSerialization.data(withJSONObject: json))

        let restored = try XCTUnwrap(backups.restored?.saveFiles)
        XCTAssertEqual(restored.count, 2)
        XCTAssertTrue(restored.allSatisfy { $0.completedMilestoneIds.isEmpty })
    }

    func test_restore_ofSaveFilesFromBeforeLivesHereSettings_startsThemOnPlainsWithAutoTimeAndWeather() throws {
        _ = seedEverything()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: try export().data) as? [String: Any])
        json["saveFiles"] = (json["saveFiles"] as? [[String: Any]])?.map { record in
            var record = record
            record["ground"] = nil
            record["weather"] = nil
            record["timeOfDay"] = nil
            return record
        }

        try restore(try JSONSerialization.data(withJSONObject: json))

        let restored = try XCTUnwrap(backups.restored?.saveFiles)
        XCTAssertEqual(restored.map { $0.ground }, [.plains, .plains])
        XCTAssertEqual(restored.map { $0.weather }, [.auto, .auto])
        XCTAssertEqual(restored.map { $0.timeOfDay }, [.auto, .auto])
    }

    func test_export_writesEachSaveFilesGroundAndWeather() throws {
        _ = seedEverything()
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: try export().data) as? [String: Any])

        let grounds = (json["saveFiles"] as? [[String: Any]])?.compactMap { $0["ground"] as? String }
        XCTAssertEqual(grounds.map(Set.init), ["caveFloor", "plains"])
        let weathers = (json["saveFiles"] as? [[String: Any]])?.compactMap { $0["weather"] as? String }
        XCTAssertEqual(weathers.map(Set.init), ["fireflies", "auto"])
    }

    // MARK: Pokémon hunt state

    func test_restore_onTheSameData_leavesEveryPokemonAlone() throws {
        _ = seedEverything()
        CaughtBallSync(catchRepository: catches, pokemonRepository: pokemon).sync(number: 1)

        try restore(try export().data)

        XCTAssertEqual(backups.restored?.pokemon.count, 0)
    }

    func test_restore_bringsBackHuntSettings_andDerivesCaughtBallsFromTheRestoredCatches() throws {
        _ = seedEverything()
        let file = try export()
        setUp()

        try restore(file.data)

        let restored = try XCTUnwrap(backups.restored)
        XCTAssertEqual(restored.pokemon.map { $0.number }, [1, 2])
        let ivysaur = restored.pokemon[0]
        XCTAssertEqual(ivysaur.caughtBall, "ultra")
        XCTAssertEqual(ivysaur.caughtDescription, "Caught")
        let venusaur = restored.pokemon[1]
        XCTAssertEqual(venusaur.name, "Venusaur")
        XCTAssertEqual(venusaur.encounters, 4321)
        XCTAssertTrue(venusaur.isBeingHunted)
        XCTAssertEqual(venusaur.game, .Sword)
        XCTAssertEqual(venusaur.generation, 8)
        XCTAssertEqual(venusaur.huntMethod, .Masuda)
        XCTAssertTrue(venusaur.isShinyCharmActive)
        XCTAssertEqual(venusaur.shinyOdds, 512)
        XCTAssertEqual(venusaur.increment, 5)
        XCTAssertEqual(venusaur.phases.map { $0.encounters }, [1234])
        XCTAssertEqual(venusaur.caughtBall, CatchRules.noBall)
    }

    func test_restore_resetsPokemonMissingFromTheBackup() throws {
        let file = try export()
        let charmeleon = Pokemon(newlyAddedNamed: "Charmeleon", number: 4)
        charmeleon.encounters = 99
        charmeleon.isBeingHunted = true
        pokemon.insert(charmeleon)

        try restore(file.data)

        let reset = try XCTUnwrap(backups.restored?.pokemon.first { $0.number == 4 })
        XCTAssertEqual(reset.encounters, 0)
        XCTAssertFalse(reset.isBeingHunted)
    }

    // MARK: Summary

    func test_summary_countsCaughtShiniesAndCollections() throws {
        _ = seedEverything()

        let summary = try GetBackupSummaryHandler().handle(GetBackupSummaryQuery(data: try export().data))

        XCTAssertEqual(summary, BackupSummary(createdDate: exportDate, catchCount: 1, huntCount: 1, journeyCount: 1, bingoBoardCount: 1))
    }

    // MARK: Invalid files

    func test_restore_ofAFileThatIsNotABackup_failsWithoutTouchingData() {
        XCTAssertThrowsError(try restore(Data("{\"hello\": 1}".utf8))) { error in
            XCTAssertEqual(error as? BackupFileError, .unreadable)
        }
        XCTAssertNil(backups.restored)
    }

    func test_restore_ofABackupFromANewerFormat_isRefused() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: try export().data) as? [String: Any])
        json["formatVersion"] = BackupDocument.currentFormatVersion + 1

        XCTAssertThrowsError(try restore(try JSONSerialization.data(withJSONObject: json))) { error in
            XCTAssertEqual(error as? BackupFileError, .newerFormat)
        }
        XCTAssertNil(backups.restored)
    }

    func test_restore_ofABackupWithAnUnknownGame_isRefused() throws {
        _ = seedEverything()
        let text = String(decoding: try export().data, as: UTF8.self).replacingOccurrences(of: "\"Scarlet\"", with: "\"Unknown Game\"")

        XCTAssertThrowsError(try restore(Data(text.utf8))) { error in
            XCTAssertEqual(error as? BackupFileError, .unreadable)
        }
    }

    func test_restore_passesOnRepositoryFailures() throws {
        backups.failsToRestore = true

        XCTAssertThrowsError(try restore(try export().data)) { error in
            XCTAssertEqual(error as? BackupRestoreError, .saveFailed)
        }
    }

    func test_backupsMadeBeforeCatchesHeldOnlyTheirFinalPhase_areSeparatedWhenRestored() throws {
        let phase = Catch(number: 0, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 300, isShinyCharmActive: false, caughtDate: exportDate)
        phase.encounterTotalAtFind = 4300
        let caught = Catch(number: 1, caughtBall: "ultra", game: .Platinum, huntMethod: .Encounters, encounters: 1000, isShinyCharmActive: false, caughtDate: exportDate)
        caught.encounterTotalAtFind = 5000
        caught.phases = [CatchPhase(catchId: phase.id, foundAt: 300)]
        var document = BackupDocument(pokemon: [], catches: [phase, caught], hunts: [], journeys: [], bingoBoards: [], activeMoves: nil, encounterLedger: nil,
                                      yearlyGoals: [], dailyEncounters: [], settings: BackedUpSettings(), appliedRoundEvents: AppliedRoundEvents(), createdDate: exportDate)

        XCTAssertEqual(try BackupDocument.decode(from: document.encode()).makeCatches().last?.encounters, 1000)

        document.catchesCountOnlyTheirFinalPhase = nil

        XCTAssertEqual(try BackupDocument.decode(from: document.encode()).makeCatches().last?.encounters, 700)
    }
}
