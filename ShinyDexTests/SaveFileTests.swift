import XCTest
@testable import ShinyDex

final class SaveFileTests: XCTestCase {
    private var pokemon: InMemoryPokemonRepository!
    private var catches: InMemoryCatchRepository!
    private var saveFiles: InMemorySaveFileRepository!
    private var placements: InMemoryCatchPlacementRepository!
    private var journeys: InMemoryJourneyRepository!
    private var now = Date(timeIntervalSince1970: 1_700_000_000)

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: ["Bulbasaur", "Ivysaur", "Venusaur", "Charmander"])
        catches = InMemoryCatchRepository()
        saveFiles = InMemorySaveFileRepository()
        placements = InMemoryCatchPlacementRepository()
        journeys = InMemoryJourneyRepository()
    }

    private func createSaveFile(_ game: Games, _ fields: SaveFileFields = SaveFileFields()) -> SaveFileID {
        defer { now = now.addingTimeInterval(60) }
        return CreateSaveFileHandler(saveFileRepository: saveFiles, makeCurrentDate: { self.now }).handle(CreateSaveFileCommand(game: game, fields: fields))
    }

    private func logCatch(_ number: Int, in game: Games = .Platinum, isFailed: Bool = false) -> CatchID {
        let caught = Catch(pokemon: pokemon.get(number: number)!, caughtBall: "poke", caughtDate: now, isFailed: isFailed)
        caught.game = game
        catches.insert(caught)
        return CatchID(rawValue: caught.id)
    }

    private func setOrigin(_ catchId: CatchID, _ saveFileId: SaveFileID?) {
        SetCatchOriginHandler(saveFileRepository: saveFiles, catchPlacementRepository: placements, catchRepository: catches, makeCurrentDate: { self.now })
            .handle(SetCatchOriginCommand(catchId: catchId, saveFileId: saveFileId))
    }

    private var mover: MoveCatchHandler {
        return MoveCatchHandler(saveFileRepository: saveFiles, catchPlacementRepository: placements, catchRepository: catches, makeCurrentDate: {
            self.now = self.now.addingTimeInterval(60)
            return self.now
        })
    }

    private func getWhereabouts(_ catchId: CatchID) -> CatchWhereabouts? {
        return GetCatchWhereaboutsHandler(saveFileRepository: saveFiles, catchPlacementRepository: placements, catchRepository: catches)
            .handle(GetCatchWhereaboutsQuery(catchId: catchId))
    }

    private func getCollection() -> GameCollection {
        return GetGameCollectionHandler(saveFileRepository: saveFiles, catchPlacementRepository: placements, catchRepository: catches).handle(GetGameCollectionQuery())
    }

    private func getDetails(_ saveFileId: SaveFileID) -> SaveFileDetails? {
        return GetSaveFileDetailsHandler(saveFileRepository: saveFiles, catchPlacementRepository: placements, catchRepository: catches,
                                         pokemonRepository: pokemon, journeyRepository: journeys).handle(GetSaveFileDetailsQuery(saveFileId: saveFileId))
    }

    func test_saveFile_normalizesItsDetails_andFallsBackToTheGameName() {
        let saveFile = SaveFile(game: .Emerald, label: "   ", trainerName: "  Brendanito ", trainerId: 70_000)

        XCTAssertEqual(saveFile.label, "Emerald")
        XCTAssertEqual(saveFile.trainerName, "Brendan")
        XCTAssertNil(saveFile.trainerId)
        XCTAssertEqual(SaveFile(game: .Emerald, trainerId: 65_535).trainerId, 65_535)
    }

    func test_saveFile_keepsAGirlTrainer_onlyInGamesThatHaveOne() {
        XCTAssertEqual(SaveFile(game: .Crystal, trainerGender: .girl).trainerGender, .girl)
        XCTAssertEqual(SaveFile(game: .Gold, trainerGender: .boy).trainerGender, .boy)
        XCTAssertNil(SaveFile(game: .Gold, trainerGender: .girl).trainerGender)
        XCTAssertNil(SaveFile(game: .Emerald).trainerGender)
    }

    func test_collection_groupsSaveFilesByGameInGameOrder() {
        _ = createSaveFile(.Platinum, SaveFileFields(label: "Living dex"))
        _ = createSaveFile(.Emerald)
        _ = createSaveFile(.Platinum, SaveFileFields(label: "Shiny file", trainerName: "Dawn", trainerId: 1234, language: .english, trainerGender: .girl))

        let collection = getCollection()

        XCTAssertEqual(collection.ownedGames.map { $0.game }, [.Emerald, .Platinum])
        XCTAssertEqual(collection.ownedGames.last?.saveFiles.map { $0.label }, ["Living dex", "Shiny file"])
        XCTAssertEqual(collection.ownedGames.last?.saveFiles.last?.trainerId, 1234)
        XCTAssertEqual(collection.ownedGames.last?.saveFiles.last?.trainerGender, .girl)
        XCTAssertEqual(collection.saveFileCount, 3)
    }

    func test_livesHereGroundAndWeather_startOnClearPlains_areSavedPerSaveFile_andSurviveEditing() {
        let platinum = createSaveFile(.Platinum)
        let emerald = createSaveFile(.Emerald)
        let setGround = SetLivesHereGroundHandler(saveFileRepository: saveFiles)

        XCTAssertEqual(getDetails(platinum)?.ground, .plains)
        XCTAssertEqual(getDetails(platinum)?.weather, .auto)
        XCTAssertEqual(getDetails(platinum)?.timeOfDay, .auto)

        setGround.handle(SetLivesHereGroundCommand(saveFileId: platinum, ground: .snow))
        setGround.handle(SetLivesHereGroundCommand(saveFileId: emerald, ground: .volcanicAsh))
        SetLivesHereWeatherHandler(saveFileRepository: saveFiles).handle(SetLivesHereWeatherCommand(saveFileId: platinum, weather: .snow))
        SetLivesHereTimeOfDayHandler(saveFileRepository: saveFiles).handle(SetLivesHereTimeOfDayCommand(saveFileId: platinum, timeOfDay: .night))
        var stored = saveFiles.getAll().first { $0.id == platinum.rawValue }!
        stored.completeMilestone("coal-badge", on: nil)
        saveFiles.save(stored)
        UpdateSaveFileHandler(saveFileRepository: saveFiles).handle(UpdateSaveFileCommand(saveFileId: platinum, fields: SaveFileFields(label: "Living dex")))

        XCTAssertEqual(getDetails(platinum)?.ground, .snow)
        XCTAssertEqual(getDetails(emerald)?.ground, .volcanicAsh)
        XCTAssertEqual(getDetails(platinum)?.weather, .snow)
        XCTAssertEqual(getDetails(emerald)?.weather, .auto)
        XCTAssertEqual(getDetails(platinum)?.timeOfDay, .night)
        XCTAssertEqual(saveFiles.getAll().first { $0.id == platinum.rawValue }?.completedMilestoneIds, ["coal-badge"])
    }

    func test_details_describeEachResidentsEvolutionLineAndWaterTyping() {
        let platinum = createSaveFile(.Platinum)
        let ivysaur = logCatch(1)
        let charmander = logCatch(3)
        setOrigin(ivysaur, platinum)
        setOrigin(charmander, platinum)
        let water = CatchProfile(catchRate: 45, types: ["water"], weightInHectograms: 85)
        let grass = CatchProfile(catchRate: 45, types: ["grass", "poison"], weightInHectograms: 130)
        let catchData = PokemonCatchData(profilesByNumber: [1: SpeciesCatchProfiles(standard: grass, profilesByFormId: [:]),
                                                           3: SpeciesCatchProfiles(standard: water, profilesByFormId: [:])])

        let details = GetSaveFileDetailsHandler(saveFileRepository: saveFiles, catchPlacementRepository: placements, catchRepository: catches,
                                                pokemonRepository: pokemon, journeyRepository: journeys,
                                                evolutions: Evolutions(evolvesFrom: [-1, 0, 1, -1]), catchData: catchData)
            .handle(GetSaveFileDetailsQuery(saveFileId: platinum))

        XCTAssertEqual(details?.residentTraits[ivysaur], LivesHereResidentTraits(evolutionLineRoot: 0, isWaterType: false))
        XCTAssertEqual(details?.residentTraits[charmander], LivesHereResidentTraits(evolutionLineRoot: 3, isWaterType: true))
    }

    func test_favourites_comeFirst_inTheCollectionAndWhenPickingAFile_andSurviveEditing() {
        let emerald = createSaveFile(.Emerald)
        let platinum = createSaveFile(.Platinum, SaveFileFields(label: "Shiny file"))
        let favourite = SetSaveFileFavouriteHandler(saveFileRepository: saveFiles)
        favourite.handle(SetSaveFileFavouriteCommand(saveFileId: platinum, isFavourite: true))
        UpdateSaveFileHandler(saveFileRepository: saveFiles).handle(UpdateSaveFileCommand(saveFileId: platinum, fields: SaveFileFields(label: "Living dex")))
        let catchId = logCatch(0)

        let collection = getCollection()

        XCTAssertEqual(collection.favourites.map { $0.label }, ["Living dex"])
        XCTAssertEqual(collection.ownedGames.map { $0.game }, [.Emerald, .Platinum])
        XCTAssertEqual(collection.saveFileCount, 2)
        XCTAssertEqual(getWhereabouts(catchId)?.saveFiles.map { $0.id }, [platinum, emerald])

        favourite.handle(SetSaveFileFavouriteCommand(saveFileId: platinum, isFavourite: false))

        XCTAssertEqual(getCollection().favourites, [])
        XCTAssertEqual(getWhereabouts(catchId)?.saveFiles.map { $0.id }, [emerald, platinum])
    }

    func test_origin_mustBeAFileOfTheCatchesGame_andCanBeCleared() {
        let platinum = createSaveFile(.Platinum)
        let emerald = createSaveFile(.Emerald)
        let charmander = logCatch(3)

        setOrigin(charmander, emerald)
        XCTAssertNil(getWhereabouts(charmander)?.origin, "A Platinum catch can't come from an Emerald file")

        setOrigin(charmander, platinum)
        let whereabouts = getWhereabouts(charmander)
        XCTAssertEqual(whereabouts?.origin?.id, platinum)
        XCTAssertEqual(whereabouts?.home?.id, platinum, "A catch lives where it was caught until it moves")
        XCTAssertEqual(whereabouts?.saveFiles.map { $0.id }, [emerald, platinum])

        setOrigin(charmander, nil)
        XCTAssertNil(getWhereabouts(charmander)?.origin)
        XCTAssertTrue(placements.getAll().isEmpty)
    }

    func test_moves_buildAHistory_andTheLatestStopIsHome() throws {
        let platinum = createSaveFile(.Platinum)
        let pearl = createSaveFile(.Pearl)
        let heartGold = createSaveFile(.Heartgold)
        let charmander = logCatch(3)
        setOrigin(charmander, platinum)

        mover.handle(MoveCatchCommand(catchId: charmander, saveFileId: pearl))
        mover.handle(MoveCatchCommand(catchId: charmander, saveFileId: pearl))
        mover.handle(MoveCatchCommand(catchId: charmander, saveFileId: heartGold))

        let whereabouts = try XCTUnwrap(getWhereabouts(charmander))
        XCTAssertEqual(whereabouts.history.map { $0.saveFile.id }, [platinum, pearl, heartGold], "Moving to where it already lives does nothing")
        XCTAssertEqual(whereabouts.history.map { $0.isCaught }, [true, false, false])
        XCTAssertEqual(whereabouts.home?.id, heartGold)
        XCTAssertEqual(whereabouts.origin?.id, platinum)
        XCTAssertFalse(whereabouts.moveChoices.contains { $0.id == heartGold })
        XCTAssertTrue(whereabouts.canUndoMove)

        mover.handle(UndoCatchMoveCommand(catchId: charmander))
        mover.handle(UndoCatchMoveCommand(catchId: charmander))
        mover.handle(UndoCatchMoveCommand(catchId: charmander))

        let undone = try XCTUnwrap(getWhereabouts(charmander))
        XCTAssertEqual(undone.history.map { $0.saveFile.id }, [platinum], "Undo never removes where it was caught")
        XCTAssertFalse(undone.canUndoMove)
    }

    func test_aMovedCatchWithoutAnOrigin_livesInItsLatestFile() {
        let pearl = createSaveFile(.Pearl)
        let charmander = logCatch(3)

        mover.handle(MoveCatchCommand(catchId: charmander, saveFileId: pearl))

        XCTAssertNil(getWhereabouts(charmander)?.origin)
        XCTAssertEqual(getWhereabouts(charmander)?.home?.id, pearl)
    }

    func test_failedCatches_haveNoWhereabouts_andAreNotCounted() {
        let platinum = createSaveFile(.Platinum)
        let failed = logCatch(3, isFailed: true)

        setOrigin(failed, platinum)
        mover.handle(MoveCatchCommand(catchId: failed, saveFileId: platinum))

        XCTAssertNil(getWhereabouts(failed))
        XCTAssertTrue(placements.getAll().isEmpty)
    }

    func test_details_listWhatLivesAndWasCaughtOnAFile() throws {
        let platinum = createSaveFile(.Platinum, SaveFileFields(label: "Main"))
        let pearl = createSaveFile(.Pearl)
        let charmander = logCatch(3)
        let bulbasaur = logCatch(0)
        setOrigin(charmander, platinum)
        setOrigin(bulbasaur, platinum)
        mover.handle(MoveCatchCommand(catchId: bulbasaur, saveFileId: pearl))

        let details = try XCTUnwrap(getDetails(platinum))
        XCTAssertEqual(details.summary.label, "Main")
        XCTAssertEqual(details.living.map { $0.id }, [charmander])
        XCTAssertEqual(Set(details.caughtHere.map { $0.id }), [charmander, bulbasaur])
        XCTAssertEqual(details.summary.livingCount, 1)
        XCTAssertEqual(details.summary.caughtCount, 2)
        XCTAssertEqual(getDetails(pearl)?.living.map { $0.id }, [bulbasaur])
    }

    func test_updatingAFile_keepsItsGameAndJourneys() throws {
        let platinum = createSaveFile(.Platinum)
        let journeyId = JourneyID(rawValue: UUID())
        LinkJourneyToSaveFileHandler(saveFileRepository: saveFiles).handle(LinkJourneyToSaveFileCommand(journeyId: journeyId, saveFileId: platinum))

        UpdateSaveFileHandler(saveFileRepository: saveFiles).handle(UpdateSaveFileCommand(saveFileId: platinum,
                                                                                         fields: SaveFileFields(label: "Renamed", trainerName: "Lucas", trainerId: 99, language: .japanese,
                                                                                                                trainerGender: .boy)))

        let updated = try XCTUnwrap(saveFiles.getAll().first)
        XCTAssertEqual(updated.game, .Platinum)
        XCTAssertEqual(updated.label, "Renamed")
        XCTAssertEqual(updated.language, .japanese)
        XCTAssertEqual(updated.trainerGender, .boy)
        XCTAssertEqual(updated.journeyIds, [journeyId.rawValue])
    }

    func test_aJourney_linksToOneFileAtATime() {
        let platinum = createSaveFile(.Platinum)
        let pearl = createSaveFile(.Pearl)
        let journeyId = JourneyID(rawValue: UUID())
        let link = LinkJourneyToSaveFileHandler(saveFileRepository: saveFiles)
        let get = GetJourneySaveFileHandler(saveFileRepository: saveFiles, catchPlacementRepository: placements, catchRepository: catches)

        link.handle(LinkJourneyToSaveFileCommand(journeyId: journeyId, saveFileId: platinum))
        link.handle(LinkJourneyToSaveFileCommand(journeyId: journeyId, saveFileId: pearl))
        XCTAssertEqual(get.handle(GetJourneySaveFileQuery(journeyId: journeyId)).linked?.id, pearl)
        XCTAssertEqual(saveFiles.getAll().filter { $0.journeyIds.contains(journeyId.rawValue) }.count, 1)

        link.handle(LinkJourneyToSaveFileCommand(journeyId: journeyId, saveFileId: nil))
        XCTAssertNil(get.handle(GetJourneySaveFileQuery(journeyId: journeyId)).linked)
    }

    func test_deletingAFile_removesItsPlacements_soCatchesFallBackToWhereTheyWereBefore() {
        let platinum = createSaveFile(.Platinum)
        let pearl = createSaveFile(.Pearl)
        let charmander = logCatch(3)
        setOrigin(charmander, platinum)
        mover.handle(MoveCatchCommand(catchId: charmander, saveFileId: pearl))

        DeleteSaveFileHandler(saveFileRepository: saveFiles, catchPlacementRepository: placements).handle(DeleteSaveFileCommand(saveFileId: pearl))

        XCTAssertEqual(getWhereabouts(charmander)?.home?.id, platinum)
        XCTAssertEqual(getCollection().saveFileCount, 1)
    }

    private var rules: CatchSaveFileRules {
        return CatchSaveFileRules(saveFileRepository: saveFiles, catchPlacementRepository: placements)
    }

    private func logWithRules(_ number: Int, in game: Games) -> CatchID? {
        let hunted = pokemon.get(number: number)!
        hunted.game = game
        pokemon.save(hunted)
        return LogCatchHandler(catchRepository: catches, pokemonRepository: pokemon, ledgerRepository: InMemoryEncounterLedgerRepository(), saveFileRules: rules,
                               makeCurrentDate: { self.now }).handle(LogCatchCommand(number: number, outcome: .caught(ball: "poke"), date: now))
    }

    func test_loggingACatch_picksTheOnlySaveFileOfItsGame() throws {
        let platinum = createSaveFile(.Platinum)

        let charmander = try XCTUnwrap(logWithRules(3, in: .Platinum))

        XCTAssertEqual(getWhereabouts(charmander)?.origin?.id, platinum)
    }

    func test_loggingACatch_leavesTheFileOpen_withNoneOrSeveralFilesOfItsGame() throws {
        _ = createSaveFile(.Platinum)
        _ = createSaveFile(.Platinum)

        let twoFiles = try XCTUnwrap(logWithRules(3, in: .Platinum))
        let noFile = try XCTUnwrap(logWithRules(0, in: .Emerald))

        XCTAssertNil(getWhereabouts(twoFiles)?.origin)
        XCTAssertNil(getWhereabouts(noFile)?.origin)
    }

    func test_changingACatchesGame_forgetsAnOriginFromTheOldGame_butKeepsItsMoves() throws {
        let heartGold = createSaveFile(.Heartgold)
        let platinum = createSaveFile(.Platinum)
        let charmander = logCatch(3, in: .Heartgold)
        setOrigin(charmander, heartGold)
        mover.handle(MoveCatchCommand(catchId: charmander, saveFileId: platinum))
        let update = UpdateCatchHandler(catchRepository: catches, pokemonRepository: pokemon, saveFileRules: rules)

        try update.handle(UpdateCatchCommand(catchId: charmander, change: .game(.Heartgold)))
        XCTAssertEqual(getWhereabouts(charmander)?.origin?.id, heartGold, "Picking the same game keeps the file")

        try update.handle(UpdateCatchCommand(catchId: charmander, change: .game(.SoulSilver)))
        let whereabouts = try XCTUnwrap(getWhereabouts(charmander))
        XCTAssertNil(whereabouts.origin)
        XCTAssertEqual(whereabouts.home?.id, platinum)
    }

    func test_movesOnlyGoToGamesTheCatchCanReach() throws {
        let platinum = createSaveFile(.Platinum)
        let emerald = createSaveFile(.Emerald)
        let black = createSaveFile(.Black)
        let charmander = logCatch(3)
        setOrigin(charmander, platinum)

        XCTAssertEqual(getWhereabouts(charmander)?.moveChoices.map { $0.id }, [black])
        XCTAssertEqual(getDetails(platinum)?.moveChoices[charmander]?.map { $0.id }, [black])

        mover.handle(MoveCatchCommand(catchId: charmander, saveFileId: emerald))
        XCTAssertEqual(getWhereabouts(charmander)?.home?.id, platinum, "A Platinum catch can't go back to Emerald")

        mover.handle(MoveCatchCommand(catchId: charmander, saveFileId: black))
        let whereabouts = try XCTUnwrap(getWhereabouts(charmander))
        XCTAssertEqual(whereabouts.home?.id, black)
        XCTAssertTrue(whereabouts.moveChoices.isEmpty, "Once in Black it can't return to Platinum")
        XCTAssertEqual(whereabouts.origin?.id, platinum, "It keeps where it was caught")
        XCTAssertEqual(catches.get(id: charmander.rawValue)?.game, .Platinum)
        XCTAssertEqual(getDetails(black)?.summary.livingCount, 1)
        XCTAssertEqual(getDetails(platinum)?.summary.livingCount, 0)
    }
}
