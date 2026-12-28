import Foundation

final class AppContainer {
    let coreDataStack: CoreDataStack
    let resourceLoader: ResourceLoader
    let keyValueStore: KeyValueStore
    let backupFolder: BackupFolder
    let saveSyncLinkFolder: SaveSyncLinkFolder
    let linkConnectionStatus: LinkConnectionStatus
    let nearbyDeviceFinder: NearbyDeviceFinder
    let storeChangeObserver: StoreChangeObserver
    let gameAvailability: GameAvailability
    lazy var pokemonLocations = PokemonLocationsLoader.load(from: resourceLoader)
    lazy var safariZoneEncounters = SafariZoneEncountersLoader.load(from: resourceLoader)
    lazy var evolutionMethods = EvolutionMethodsLoader.load(from: resourceLoader)
    lazy var learnsets = PokemonLearnsetsLoader.load(from: resourceLoader)
    lazy var baseStats = PokemonBaseStatsLoader.load(from: resourceLoader)
    lazy var effortYields = PokemonBaseStatsLoader.loadEffortYields(from: resourceLoader)
    lazy var moveCategories = MoveCategoriesLoader.load(from: resourceLoader)
    lazy var catchData = PokemonCatchDataLoader.load(from: resourceLoader)
    lazy var moveTyping = MoveTypingLoader.load(from: resourceLoader)
    lazy var milestoneCatalog = MilestoneCatalogLoader.load(from: resourceLoader)
    lazy var photoSpotCatalog = PhotoSpotsLoader.load(from: resourceLoader)
    let locationLinkProvider: LocationLinkProvider
    let evolutions: Evolutions
    let forms: PokemonForms
    let abilities: PokemonAbilities
    let genders: PokemonGenders
    let bingoTemplates: BingoTemplates
    let ppPresets: PPPresets

    let pokemonRepository: PokemonRepository
    let catchRepository: CatchRepository
    let huntRepository: HuntRepository
    let journeyRepository: JourneyRepository
    let bingoBoardRepository: BingoBoardRepository
    let moveRepository: MoveRepository
    let encounterLedgerRepository: EncounterLedgerRepository
    let yearlyGoalRepository: YearlyGoalRepository
    let teamRepository: TeamRepository
    let unownChallengeRepository: UnownChallengeRepository
    let saveFileRepository: SaveFileRepository
    let catchPlacementRepository: CatchPlacementRepository
    let photoRepository: PhotoRepository
    let dailyEncountersRepository: DailyEncountersRepository
    let backupRepository: BackupRepository
    let appliedRoundEventsRepository: AppliedRoundEventsRepository

    init(coreDataStack: CoreDataStack, resourceLoader: ResourceLoader, keyValueStore: KeyValueStore, locationLinkProvider: LocationLinkProvider, backupFolder: BackupFolder,
         saveSyncLinkFolder: SaveSyncLinkFolder, appliedRoundEventsRepository: AppliedRoundEventsRepository, linkConnectionStatus: LinkConnectionStatus, nearbyDeviceFinder: NearbyDeviceFinder) {
        self.coreDataStack = coreDataStack
        self.backupFolder = backupFolder
        self.saveSyncLinkFolder = saveSyncLinkFolder
        self.appliedRoundEventsRepository = appliedRoundEventsRepository
        self.linkConnectionStatus = linkConnectionStatus
        self.nearbyDeviceFinder = nearbyDeviceFinder
        storeChangeObserver = CoreDataStoreChangeObserver(context: coreDataStack.viewContext)
        self.resourceLoader = resourceLoader
        self.keyValueStore = keyValueStore
        self.locationLinkProvider = locationLinkProvider
        evolutions = EvolutionsLoader.load(from: resourceLoader)
        forms = PokemonFormsLoader.load(from: resourceLoader)
        abilities = PokemonAbilitiesLoader.load(from: resourceLoader)
        genders = PokemonGendersLoader.load(from: resourceLoader)
        ppPresets = PPPresetsLoader.load(from: resourceLoader)
        gameAvailability = GameAvailabilityLoader.load(from: resourceLoader)
        bingoTemplates = BingoTemplatesLoader.load(from: resourceLoader, pokemonNames: resourceLoader.loadLines(ofTextResource: "allGens"), forms: forms)

        let context = coreDataStack.viewContext
        pokemonRepository = CoreDataPokemonRepository(managedContext: context)
        catchRepository = CoreDataCatchRepository(managedContext: context)
        huntRepository = CoreDataHuntRepository(managedContext: context)
        journeyRepository = CoreDataJourneyRepository(managedContext: context)
        bingoBoardRepository = CoreDataBingoBoardRepository(managedContext: context)
        moveRepository = CoreDataMoveRepository(managedContext: context)
        encounterLedgerRepository = CoreDataEncounterLedgerRepository(managedContext: context)
        yearlyGoalRepository = CoreDataYearlyGoalRepository(managedContext: context)
        teamRepository = CoreDataTeamRepository(managedContext: context)
        unownChallengeRepository = CoreDataUnownChallengeRepository(managedContext: context)
        saveFileRepository = CoreDataSaveFileRepository(managedContext: context)
        catchPlacementRepository = CoreDataCatchPlacementRepository(managedContext: context)
        photoRepository = CoreDataPhotoRepository(managedContext: context)
        dailyEncountersRepository = CoreDataDailyEncountersRepository(managedContext: context)
        backupRepository = CoreDataBackupRepository(managedContext: context)
    }

    private let odds = OddsService()
    private let probability = ProbabilityService()

    // MARK: Pokémon

    var getHuntForecast: GetHuntForecastHandler { GetHuntForecastHandler(pokemonRepository: pokemonRepository, dailyEncountersRepository: dailyEncountersRepository, odds: odds) }
    var getOddsCurve: GetOddsCurveHandler { GetOddsCurveHandler(pokemonRepository: pokemonRepository, odds: odds, probability: probability, getHuntForecast: getHuntForecast) }
    var getPokemonDetails: GetPokemonDetailsHandler { GetPokemonDetailsHandler(pokemonRepository: pokemonRepository, catchRepository: catchRepository, odds: odds, probability: probability) }
    var getAllPokemon: GetAllPokemonHandler { GetAllPokemonHandler(pokemonRepository: pokemonRepository) }
    var getPokedex: GetPokedexHandler { GetPokedexHandler(pokemonRepository: pokemonRepository, catchRepository: scopedCatchRepository, availability: gameAvailability, journeyRepository: journeyRepository) }
    var getLocationNeighbours: GetLocationNeighboursHandler { GetLocationNeighboursHandler(pokemonRepository: pokemonRepository, locations: pokemonLocations, expectationFinder: shinyExpectationFinder) }
    var getHuntPlaces: GetHuntPlacesHandler { GetHuntPlacesHandler(suggester: huntSuggester, scopeReader: huntingScopeReader, expectationFinder: shinyExpectationFinder) }
    var shinyExpectationFinder: ShinyExpectationFinder { ShinyExpectationFinder(suggester: huntSuggester, scopeReader: huntingScopeReader, getMode: getHuntSuggestionMode) }
    var getPreferredCatchBall: GetPreferredCatchBallHandler { GetPreferredCatchBallHandler(keyValueStore: keyValueStore) }
    var savePreferredCatchBall: SavePreferredCatchBallHandler { SavePreferredCatchBallHandler(keyValueStore: keyValueStore) }
    var getSafariZone: GetSafariZoneHandler { GetSafariZoneHandler(keyValueStore: keyValueStore, pokemonRepository: pokemonRepository, encounters: safariZoneEncounters) }
    var getSafariArea: GetSafariAreaHandler { GetSafariAreaHandler(keyValueStore: keyValueStore, pokemonRepository: pokemonRepository, encounters: safariZoneEncounters) }
    var updateSafariZone: UpdateSafariZoneHandler { UpdateSafariZoneHandler(keyValueStore: keyValueStore) }
    var getSafariObjectGuide: GetSafariObjectGuideHandler { GetSafariObjectGuideHandler() }
    var getPokemonLocations: GetPokemonLocationsHandler { GetPokemonLocationsHandler(pokemonRepository: pokemonRepository, locations: pokemonLocations, availability: gameAvailability, evolutions: evolutions) }
    var getLocationsOverview: GetLocationsOverviewHandler { GetLocationsOverviewHandler(pokemonRepository: pokemonRepository, getPokemonLocations: getPokemonLocations, getGameChoices: getGameChoices) }
    var getEvolutionTree: GetEvolutionTreeHandler { GetEvolutionTreeHandler(pokemonRepository: pokemonRepository, catchRepository: catchRepository, evolutions: evolutions, evolutionMethods: evolutionMethods, availability: gameAvailability, scopeReader: huntingScopeReader) }
    var getGameChoices: GetGameChoicesHandler { GetGameChoicesHandler(availability: gameAvailability, scopeReader: huntingScopeReader) }
    var previewHuntSettings: PreviewHuntSettingsHandler { PreviewHuntSettingsHandler(odds: odds) }
    var saveHuntSettings: SaveHuntSettingsHandler { SaveHuntSettingsHandler(pokemonRepository: pokemonRepository, odds: odds) }
    var applyHuntSettingsToAll: ApplyHuntSettingsToAllHandler { ApplyHuntSettingsToAllHandler(pokemonRepository: pokemonRepository, odds: odds) }
    var applyHuntSettingsToRegion: ApplyHuntSettingsToRegionHandler { ApplyHuntSettingsToRegionHandler(pokemonRepository: pokemonRepository, odds: odds) }
    var changeEncounters: ChangeEncountersHandler { ChangeEncountersHandler(pokemonRepository: pokemonRepository, catchRepository: catchRepository, ledgerRepository: encounterLedgerRepository, dailyEncountersRepository: dailyEncountersRepository, odds: odds) }
    var changeChain: ChangeChainHandler { ChangeChainHandler(pokemonRepository: pokemonRepository, odds: odds) }
    var setIncrement: SetIncrementHandler { SetIncrementHandler(pokemonRepository: pokemonRepository) }
    var getPokemonForms: GetPokemonFormsHandler { GetPokemonFormsHandler(forms: forms) }
    var simulateOdds: SimulateOddsHandler { SimulateOddsHandler(odds: odds, probability: probability) }
    var getLocationLink: GetLocationLinkHandler { GetLocationLinkHandler(pokemonRepository: pokemonRepository, locationLinkProvider: locationLinkProvider) }

    // MARK: Hunts

    var getHunts: GetHuntsHandler { GetHuntsHandler(huntRepository: huntRepository, pokemonRepository: pokemonRepository) }
    var createHunt: CreateHuntHandler { CreateHuntHandler(huntRepository: huntRepository, pokemonRepository: pokemonRepository) }
    var addPokemonToHunt: AddPokemonToHuntHandler { AddPokemonToHuntHandler(huntRepository: huntRepository, pokemonRepository: pokemonRepository) }
    var updateHunt: UpdateHuntHandler { UpdateHuntHandler(huntRepository: huntRepository) }
    var incrementAllInHunt: IncrementAllInHuntHandler { IncrementAllInHuntHandler(huntRepository: huntRepository, changeEncounters: changeEncounters) }
    var removePokemonFromHunt: RemovePokemonFromHuntHandler { RemovePokemonFromHuntHandler(huntRepository: huntRepository, pokemonRepository: pokemonRepository) }
    var reorderHunts: ReorderHuntsHandler { ReorderHuntsHandler(huntRepository: huntRepository) }
    var clearHunts: ClearHuntsHandler { ClearHuntsHandler(huntRepository: huntRepository, pokemonRepository: pokemonRepository) }

    // MARK: Catches

    var getCatches: GetCatchesHandler { GetCatchesHandler(catchRepository: scopedCatchRepository, pokemonRepository: pokemonRepository, forms: forms, genders: genders) }
    var getCatchDetails: GetCatchDetailsHandler { GetCatchDetailsHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, evolutions: evolutions, forms: forms, abilities: abilities, makeLearnsets: { [unowned self] in self.learnsets }, genders: genders) }
    var getCatchStatistics: GetCatchStatisticsHandler { GetCatchStatisticsHandler(catchRepository: scopedCatchRepository, pokemonRepository: pokemonRepository, ledgerRepository: encounterLedgerRepository, yearlyGoalRepository: yearlyGoalRepository, dailyEncountersRepository: dailyEncountersRepository, forms: forms, genders: genders) }
    var getBallNames: GetBallNamesHandler { GetBallNamesHandler(resourceLoader: resourceLoader) }
    var getCatchReport: GetCatchReportHandler { GetCatchReportHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, dailyEncountersRepository: dailyEncountersRepository, forms: forms) }
    var logCatch: LogCatchHandler { LogCatchHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, ledgerRepository: encounterLedgerRepository, forms: forms, genders: genders, abilities: abilities, saveFileRules: catchSaveFileRules) }
    var getCatchStats: GetCatchStatsHandler { GetCatchStatsHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, baseStats: baseStats) }
    var getLearnableMoves: GetLearnableMovesHandler { GetLearnableMovesHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, learnsets: learnsets, evolutions: evolutions) }
    var updateCatch: UpdateCatchHandler { UpdateCatchHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, forms: forms, abilities: abilities, genders: genders, saveFileRules: catchSaveFileRules) }
    var evolveCatch: EvolveCatchHandler { EvolveCatchHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, evolutions: evolutions, forms: forms, abilities: abilities, genders: genders) }
    var deleteCatch: DeleteCatchHandler { DeleteCatchHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository) }
    var logPhase: LogPhaseHandler { LogPhaseHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, ledgerRepository: encounterLedgerRepository, forms: forms, genders: genders, abilities: abilities) }
    var unlinkPhase: UnlinkPhaseHandler { UnlinkPhaseHandler(pokemonRepository: pokemonRepository) }
    var addEarlierPhase: AddEarlierPhaseHandler { AddEarlierPhaseHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository) }
    var getEarlierPhaseCandidates: GetEarlierPhaseCandidatesHandler { GetEarlierPhaseCandidatesHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, forms: forms, genders: genders) }
    var getPhases: GetPhasesHandler { GetPhasesHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, forms: forms, genders: genders) }
    var getCatchPlayback: GetCatchPlaybackHandler { GetCatchPlaybackHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, keyValueStore: keyValueStore, evolutions: evolutions, evolutionMethods: evolutionMethods, forms: forms, genders: genders, locations: pokemonLocations) }
    var saveCatchPlaybackSettings: SaveCatchPlaybackSettingsHandler { SaveCatchPlaybackSettingsHandler(catchRepository: catchRepository, keyValueStore: keyValueStore) }
    var changeCatchPhases: ChangeCatchPhasesHandler { ChangeCatchPhasesHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository) }
    var getPhaseCandidates: GetPhaseCandidatesHandler { GetPhaseCandidatesHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, forms: forms, genders: genders) }
    var removeLatestCatch: RemoveLatestCatchHandler { RemoveLatestCatchHandler(catchRepository: catchRepository, deleteCatch: deleteCatch) }

    // MARK: Battlers

    var catchHomeGame: CatchHomeGame { CatchHomeGame(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository) }
    var getTrainingPlan: GetTrainingPlanHandler {
        GetTrainingPlanHandler(catchRepository: catchRepository, baseStats: baseStats, moveCategories: moveCategories, homeGame: catchHomeGame, keyValueStore: keyValueStore)
    }
    var saveTrainingPlan: SaveTrainingPlanHandler { SaveTrainingPlanHandler(keyValueStore: keyValueStore) }
    var getEffortBattleSetup: GetEffortBattleSetupHandler {
        GetEffortBattleSetupHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, yields: effortYields, keyValueStore: keyValueStore, homeGame: catchHomeGame)
    }
    var saveEffortBattleSetup: SaveEffortBattleSetupHandler { SaveEffortBattleSetupHandler(keyValueStore: keyValueStore) }
    var logEffortBattle: LogEffortBattleHandler { LogEffortBattleHandler(catchRepository: catchRepository, getSetup: getEffortBattleSetup) }
    var getEffortTraining: GetEffortTrainingHandler { GetEffortTrainingHandler(pokemonRepository: pokemonRepository, locations: pokemonLocations, yields: effortYields) }
    var rankBattlers: RankBattlersHandler { RankBattlersHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, forms: forms, baseStats: baseStats, moveCategories: moveCategories, abilities: abilities) }
    var teamMemberLookup: TeamMemberLookup { TeamMemberLookup(rankBattlers: rankBattlers, catchRepository: catchRepository, catchData: catchData, moveTyping: moveTyping, moveCategories: moveCategories) }
    // MARK: Hunting scope

    var huntingScopeReader: HuntingScopeReader { HuntingScopeReader(keyValueStore: keyValueStore, saveFileRepository: saveFileRepository) }
    var scopedCatchRepository: ScopedCatchRepository { ScopedCatchRepository(catchRepository: catchRepository, scopeReader: huntingScopeReader) }
    var getHuntingScope: GetHuntingScopeHandler { GetHuntingScopeHandler(scopeReader: huntingScopeReader, catchRepository: catchRepository) }
    var saveHuntingScope: SaveHuntingScopeHandler { SaveHuntingScopeHandler(scopeReader: huntingScopeReader) }

    // MARK: Game collection

    var catchSaveFileRules: CatchSaveFileRules { CatchSaveFileRules(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository) }
    var getGameCollection: GetGameCollectionHandler { GetGameCollectionHandler(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository, catchRepository: catchRepository) }
    var getSaveFileDetails: GetSaveFileDetailsHandler { GetSaveFileDetailsHandler(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, journeyRepository: journeyRepository, forms: forms, evolutions: evolutions, catchData: catchData) }
    var createSaveFile: CreateSaveFileHandler { CreateSaveFileHandler(saveFileRepository: saveFileRepository) }
    var updateSaveFile: UpdateSaveFileHandler { UpdateSaveFileHandler(saveFileRepository: saveFileRepository) }
    var setSaveFileFavourite: SetSaveFileFavouriteHandler { SetSaveFileFavouriteHandler(saveFileRepository: saveFileRepository) }
    var setLivesHereGround: SetLivesHereGroundHandler { SetLivesHereGroundHandler(saveFileRepository: saveFileRepository) }
    var setLivesHereWeather: SetLivesHereWeatherHandler { SetLivesHereWeatherHandler(saveFileRepository: saveFileRepository) }
    var setLivesHereTimeOfDay: SetLivesHereTimeOfDayHandler { SetLivesHereTimeOfDayHandler(saveFileRepository: saveFileRepository) }
    var getSaveFileProgress: GetSaveFileProgressHandler { GetSaveFileProgressHandler(saveFileRepository: saveFileRepository, catalog: milestoneCatalog) }
    var setSaveFileMilestone: SetSaveFileMilestoneHandler { SetSaveFileMilestoneHandler(saveFileRepository: saveFileRepository, catalog: milestoneCatalog) }
    var deleteSaveFile: DeleteSaveFileHandler { DeleteSaveFileHandler(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository) }
    var getCatchWhereabouts: GetCatchWhereaboutsHandler { GetCatchWhereaboutsHandler(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository, catchRepository: catchRepository) }
    var setCatchOrigin: SetCatchOriginHandler { SetCatchOriginHandler(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository, catchRepository: catchRepository) }
    var moveCatch: MoveCatchHandler { MoveCatchHandler(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository, catchRepository: catchRepository) }
    var getJourneySaveFile: GetJourneySaveFileHandler { GetJourneySaveFileHandler(saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository, catchRepository: catchRepository) }
    var linkJourneyToSaveFile: LinkJourneyToSaveFileHandler { LinkJourneyToSaveFileHandler(saveFileRepository: saveFileRepository) }

    var getTeams: GetTeamsHandler { GetTeamsHandler(teamRepository: teamRepository, lookup: teamMemberLookup) }
    var getTeam: GetTeamHandler { GetTeamHandler(teamRepository: teamRepository, lookup: teamMemberLookup) }
    var getTeamCandidates: GetTeamCandidatesHandler { GetTeamCandidatesHandler(teamRepository: teamRepository, lookup: teamMemberLookup) }
    var createTeam: CreateTeamHandler { CreateTeamHandler(teamRepository: teamRepository) }
    var updateTeam: UpdateTeamHandler { UpdateTeamHandler(teamRepository: teamRepository) }
    var deleteTeam: DeleteTeamHandler { DeleteTeamHandler(teamRepository: teamRepository) }
    var getPhotoSpots: GetPhotoSpotsHandler { GetPhotoSpotsHandler(catalog: photoSpotCatalog) }
    var getPhotos: GetPhotosHandler { GetPhotosHandler(photoRepository: photoRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, catalog: photoSpotCatalog, forms: forms, genders: genders, keyValueStore: keyValueStore) }
    var getPhotoCandidates: GetPhotoCandidatesHandler { GetPhotoCandidatesHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, forms: forms, genders: genders) }
    var takePhoto: TakePhotoHandler { TakePhotoHandler(photoRepository: photoRepository, catalog: photoSpotCatalog) }
    var rearrangePhoto: RearrangePhotoHandler { RearrangePhotoHandler(photoRepository: photoRepository, catalog: photoSpotCatalog) }
    var deletePhoto: DeletePhotoHandler { DeletePhotoHandler(photoRepository: photoRepository) }
    var rankByStat: RankByStatHandler { RankByStatHandler(catchRepository: scopedCatchRepository, pokemonRepository: pokemonRepository, forms: forms, baseStats: baseStats) }

    // MARK: Achievements

    var getAchievements: GetAchievementsHandler {
        GetAchievementsHandler(catchRepository: scopedCatchRepository, pokemonRepository: pokemonRepository, huntRepository: huntRepository, yearlyGoalRepository: yearlyGoalRepository,
                               dailyEncountersRepository: dailyEncountersRepository, getJourneys: getJourneys, getBingoBoards: getBingoBoards, getBallNames: getBallNames,
                               getAutomaticBackupStatus: getAutomaticBackupStatus, getPlaybackCustomization: getPlaybackCustomization, forms: forms, evolutions: evolutions, moveCategories: moveCategories,
                               scopeReader: huntingScopeReader)
    }

    var getAchievementDetails: GetAchievementDetailsHandler {
        GetAchievementDetailsHandler(getAchievements: getAchievements, catchRepository: scopedCatchRepository, pokemonRepository: pokemonRepository, forms: forms, genders: genders)
    }
    var claimNewAchievements: ClaimNewAchievementsHandler { ClaimNewAchievementsHandler(getAchievements: getAchievements, keyValueStore: keyValueStore) }

    // MARK: Catch rates

    var getCatchRates: GetCatchRatesHandler { GetCatchRatesHandler(pokemonRepository: pokemonRepository, catchData: catchData, baseStats: baseStats) }
    var getCatchRateGames: GetCatchRateGamesHandler { GetCatchRateGamesHandler(pokemonRepository: pokemonRepository, getGameChoices: getGameChoices) }

    // MARK: Progress

    var getYearInReview: GetYearInReviewHandler { GetYearInReviewHandler(catchRepository: scopedCatchRepository, pokemonRepository: pokemonRepository, yearlyGoalRepository: yearlyGoalRepository, dailyEncountersRepository: dailyEncountersRepository, forms: forms) }
    var getYearComparison: GetYearComparisonHandler { GetYearComparisonHandler(catchRepository: scopedCatchRepository, dailyEncountersRepository: dailyEncountersRepository) }
    var getEncounterHistory: GetEncounterHistoryHandler { GetEncounterHistoryHandler(dailyEncountersRepository: dailyEncountersRepository, catchRepository: catchRepository) }
    var getEncounterDay: GetEncounterDayHandler { GetEncounterDayHandler(dailyEncountersRepository: dailyEncountersRepository, pokemonRepository: pokemonRepository, catchRepository: catchRepository, forms: forms) }
    var setYearlyGoal: SetYearlyGoalHandler { SetYearlyGoalHandler(yearlyGoalRepository: yearlyGoalRepository) }

    // MARK: Journeys

    var getJourneys: GetJourneysHandler { GetJourneysHandler(journeyRepository: journeyRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository) }
    var getJourneyDetails: GetJourneyDetailsHandler { GetJourneyDetailsHandler(journeyRepository: journeyRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, evolutions: evolutions, forms: forms, suggestionFinder: huntSuggestionFinder) }
    var getNextHunt: GetNextHuntHandler { GetNextHuntHandler(journeyRepository: journeyRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, finder: huntSuggestionFinder) }
    var huntSuggestionFinder: HuntSuggestionFinder {
        HuntSuggestionFinder(suggester: huntSuggester, catchRepository: catchRepository, pokemonRepository: pokemonRepository, getMode: getHuntSuggestionMode)
    }
    var huntSuggester: HuntSuggester { HuntSuggester(locations: pokemonLocations, availability: gameAvailability, evolutions: evolutions, catchData: catchData, odds: odds) }
    var getHuntSuggestionMode: GetHuntSuggestionModeHandler { GetHuntSuggestionModeHandler(keyValueStore: keyValueStore) }
    var chooseHuntSuggestionMode: ChooseHuntSuggestionModeHandler { ChooseHuntSuggestionModeHandler(keyValueStore: keyValueStore) }
    var getJourneyPlayback: GetJourneyPlaybackHandler { GetJourneyPlaybackHandler(journeyRepository: journeyRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository,
                                                                         saveFileRepository: saveFileRepository, keyValueStore: keyValueStore, forms: forms) }
    var choosePlaybackPlayer: ChoosePlaybackPlayerHandler { ChoosePlaybackPlayerHandler(keyValueStore: keyValueStore) }
    var getJourneyPlaybackSettings: GetJourneyPlaybackSettingsHandler { GetJourneyPlaybackSettingsHandler(keyValueStore: keyValueStore) }
    var saveJourneyPlaybackSettings: SaveJourneyPlaybackSettingsHandler { SaveJourneyPlaybackSettingsHandler(keyValueStore: keyValueStore) }
    var getPlaybackCustomization: GetPlaybackCustomizationHandler { GetPlaybackCustomizationHandler(keyValueStore: keyValueStore) }
    var getLinkableCatches: GetLinkableCatchesHandler { GetLinkableCatchesHandler(journeyRepository: journeyRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, evolutions: evolutions, forms: forms) }
    var createJourney: CreateJourneyHandler { CreateJourneyHandler(journeyRepository: journeyRepository) }
    var updateJourney: UpdateJourneyHandler { UpdateJourneyHandler(journeyRepository: journeyRepository) }
    var deleteJourney: DeleteJourneyHandler { DeleteJourneyHandler(journeyRepository: journeyRepository) }

    // MARK: Bingo

    var getBingoBoards: GetBingoBoardsHandler { GetBingoBoardsHandler(bingoBoardRepository: bingoBoardRepository, catchRepository: catchRepository) }
    var getBingoBoardDetails: GetBingoBoardDetailsHandler { GetBingoBoardDetailsHandler(bingoBoardRepository: bingoBoardRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, evolutions: evolutions, forms: forms) }
    var getBingoReplay: GetBingoReplayHandler { GetBingoReplayHandler(bingoBoardRepository: bingoBoardRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, evolutions: evolutions, forms: forms) }
    var getLinkableBingoCatches: GetLinkableBingoCatchesHandler { GetLinkableBingoCatchesHandler(bingoBoardRepository: bingoBoardRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, evolutions: evolutions, forms: forms) }
    var createBingoBoard: CreateBingoBoardHandler { CreateBingoBoardHandler(bingoBoardRepository: bingoBoardRepository) }
    var getBingoTemplates: GetBingoTemplatesHandler { GetBingoTemplatesHandler(templates: bingoTemplates, pokemonRepository: pokemonRepository) }
    var createGeneratedBingoBoard: CreateGeneratedBingoBoardHandler { CreateGeneratedBingoBoardHandler(bingoBoardRepository: bingoBoardRepository, pokemonRepository: pokemonRepository, catchRepository: catchRepository, templates: bingoTemplates) }
    var updateBingoBoard: UpdateBingoBoardHandler { UpdateBingoBoardHandler(bingoBoardRepository: bingoBoardRepository) }
    var deleteBingoBoard: DeleteBingoBoardHandler { DeleteBingoBoardHandler(bingoBoardRepository: bingoBoardRepository) }

    // MARK: Unown challenge

    var unownChallengeReader: UnownChallengeReader { UnownChallengeReader(challengeRepository: unownChallengeRepository, catchRepository: catchRepository, pokemonRepository: pokemonRepository, evolutions: evolutions, forms: forms) }
    var getUnownChallenges: GetUnownChallengesHandler { GetUnownChallengesHandler(reader: unownChallengeReader) }
    var getUnownChallenge: GetUnownChallengeHandler { GetUnownChallengeHandler(reader: unownChallengeReader) }
    var getLinkableUnownChallengeCatches: GetLinkableUnownChallengeCatchesHandler { GetLinkableUnownChallengeCatchesHandler(reader: unownChallengeReader) }
    var getUnownTargetCandidates: GetUnownTargetCandidatesHandler { GetUnownTargetCandidatesHandler(pokemonRepository: pokemonRepository, catchRepository: catchRepository, availability: gameAvailability, scopeReader: huntingScopeReader) }
    var startUnownChallenge: StartUnownChallengeHandler { StartUnownChallengeHandler(challengeRepository: unownChallengeRepository) }
    var updateUnownChallenge: UpdateUnownChallengeHandler { UpdateUnownChallengeHandler(challengeRepository: unownChallengeRepository, updateCatch: updateCatch) }
    var deleteUnownChallenge: DeleteUnownChallengeHandler { DeleteUnownChallengeHandler(challengeRepository: unownChallengeRepository) }
    var startUnownChallengeHunt: StartUnownChallengeHuntHandler { StartUnownChallengeHuntHandler(huntRepository: huntRepository, pokemonRepository: pokemonRepository, createHunt: createHunt, addPokemonToHunt: addPokemonToHunt) }

    // MARK: Moves

    var getActiveMoves: GetActiveMovesHandler { GetActiveMovesHandler(moveRepository: moveRepository) }
    var saveActiveMoves: SaveActiveMovesHandler { SaveActiveMovesHandler(moveRepository: moveRepository) }
    var getMoveOptions: GetMoveOptionsHandler { GetMoveOptionsHandler(resourceLoader: resourceLoader) }
    var getPPPresets: GetPPPresetsHandler { GetPPPresetsHandler(presets: ppPresets, getMoveOptions: getMoveOptions) }
    var applyPPPreset: ApplyPPPresetHandler { ApplyPPPresetHandler(presets: ppPresets, getMoveOptions: getMoveOptions, moveRepository: moveRepository) }

    // MARK: Backup

    var exportBackup: ExportBackupHandler { ExportBackupHandler(pokemonRepository: pokemonRepository, catchRepository: catchRepository, huntRepository: huntRepository, journeyRepository: journeyRepository, bingoBoardRepository: bingoBoardRepository, moveRepository: moveRepository, ledgerRepository: encounterLedgerRepository, yearlyGoalRepository: yearlyGoalRepository, dailyEncountersRepository: dailyEncountersRepository, teamRepository: teamRepository, saveFileRepository: saveFileRepository, catchPlacementRepository: catchPlacementRepository, photoRepository: photoRepository, unownChallengeRepository: unownChallengeRepository, appliedRoundEventsRepository: appliedRoundEventsRepository, keyValueStore: keyValueStore) }
    var getBackupSummary: GetBackupSummaryHandler { GetBackupSummaryHandler() }
    var runAutomaticBackup: RunAutomaticBackupHandler { RunAutomaticBackupHandler(exportBackup: exportBackup, backupFolder: backupFolder, keyValueStore: keyValueStore) }
    var getAutomaticBackupStatus: GetAutomaticBackupStatusHandler { GetAutomaticBackupStatusHandler(backupFolder: backupFolder, keyValueStore: keyValueStore) }
    var chooseBackupFolder: ChooseBackupFolderHandler { ChooseBackupFolderHandler(backupFolder: backupFolder, keyValueStore: keyValueStore) }
    var turnOffAutomaticBackups: TurnOffAutomaticBackupsHandler { TurnOffAutomaticBackupsHandler(backupFolder: backupFolder, keyValueStore: keyValueStore) }
    var restoreBackup: RestoreBackupHandler { RestoreBackupHandler(backupRepository: backupRepository, pokemonRepository: pokemonRepository, appliedRoundEventsRepository: appliedRoundEventsRepository, keyValueStore: keyValueStore) }

    // MARK: Device copy

    var startFindingNearbyDevices: StartFindingNearbyDevicesHandler { StartFindingNearbyDevicesHandler(finder: nearbyDeviceFinder) }
    var stopFindingNearbyDevices: StopFindingNearbyDevicesHandler { StopFindingNearbyDevicesHandler(finder: nearbyDeviceFinder) }
    var getNearbyDevices: GetNearbyDevicesHandler { GetNearbyDevicesHandler(finder: nearbyDeviceFinder) }
    var previewCopyFromDevice: PreviewCopyFromDeviceHandler { PreviewCopyFromDeviceHandler(finder: nearbyDeviceFinder, catchRepository: catchRepository, pokemonRepository: pokemonRepository, getBackupSummary: getBackupSummary) }
    var copyDataFromDevice: CopyDataFromDeviceHandler { CopyDataFromDeviceHandler(restoreBackup: restoreBackup, keyValueStore: keyValueStore) }
    var getDeviceCopyStatus: GetDeviceCopyStatusHandler { GetDeviceCopyStatusHandler(keyValueStore: keyValueStore) }

    // MARK: SaveSync link

    var applyHuntRounds: ApplyHuntRoundsHandler { ApplyHuntRoundsHandler(huntRepository: huntRepository, appliedRoundEventsRepository: appliedRoundEventsRepository, changeEncounters: changeEncounters, keyValueStore: keyValueStore) }
    var getLinkHunts: GetLinkHuntsHandler { GetLinkHuntsHandler(huntRepository: huntRepository, pokemonRepository: pokemonRepository, appliedRoundEventsRepository: appliedRoundEventsRepository) }
    var respondToLinkMessage: RespondToLinkMessageHandler { RespondToLinkMessageHandler(applyHuntRounds: applyHuntRounds, getLinkHunts: getLinkHunts) }
    var receiveFolderRounds: ReceiveFolderRoundsHandler { ReceiveFolderRoundsHandler(linkFolder: saveSyncLinkFolder, applyHuntRounds: applyHuntRounds) }
    var publishLinkHunts: PublishLinkHuntsHandler { PublishLinkHuntsHandler(linkFolder: saveSyncLinkFolder) }
    var getSaveSyncLinkStatus: GetSaveSyncLinkStatusHandler { GetSaveSyncLinkStatusHandler(connectionStatus: linkConnectionStatus, backupFolder: backupFolder, keyValueStore: keyValueStore) }

    // MARK: Menu and startup

    var getOnThisDay: GetOnThisDayHandler { GetOnThisDayHandler(catchRepository: catchRepository, pokemonRepository: pokemonRepository, forms: forms) }
    var getMenuSummary: GetMenuSummaryHandler { GetMenuSummaryHandler(getHunts: getHunts, getJourneys: getJourneys, getBingoBoards: getBingoBoards, catchRepository: scopedCatchRepository) }
    var prepareData: PrepareDataHandler { PrepareDataHandler(pokemonRepository: pokemonRepository, catchRepository: catchRepository, moveRepository: moveRepository, resourceLoader: resourceLoader, keyValueStore: keyValueStore, evolutions: evolutions) }

    static func makeLive(linkServer: SaveSyncLinkServer, nearbyDeviceFinder: NearbyDeviceFinder) -> AppContainer {
        let coreDataStack: CoreDataStack
        do {
            coreDataStack = try CoreDataStack()
        }
        catch let error as NSError {
            // Failing loudly keeps the user's store untouched; recovering by recreating it would lose their data.
            fatalError("Could not load the persistent store: \(error), \(error.userInfo)")
        }
        let backupFolder = BookmarkedBackupFolder()
        return AppContainer(
            coreDataStack: coreDataStack,
            resourceLoader: BundleResourceLoader(),
            keyValueStore: UserDefaultsStore(),
            locationLinkProvider: SerebiiLocationLinkProvider(),
            backupFolder: backupFolder,
            saveSyncLinkFolder: BookmarkedSaveSyncLinkFolder(backupFolder: backupFolder),
            appliedRoundEventsRepository: JSONFileAppliedRoundEventsRepository.makeDefault(),
            linkConnectionStatus: linkServer,
            nearbyDeviceFinder: nearbyDeviceFinder)
    }
}
