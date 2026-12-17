import XCTest
@testable import ShinyDex

final class EffortTrainingTests: XCTestCase {
    private let zubat = 0, geodude = 1, pikachu = 2, ponyta = 3, hoothoot = 4, magikarp = 5

    private func makeYield(_ stat: Stat, _ amount: Int) -> EffortValues {
        var values = Array(repeating: 0, count: Stat.allCases.count)
        values[stat.rawValue] = amount
        return EffortValues(values: values)
    }

    private lazy var yields = EffortYields(yieldsByNumber: [
        zubat: makeYield(.speed, 1), geodude: makeYield(.defense, 1), pikachu: makeYield(.speed, 2),
        ponyta: makeYield(.speed, 1), hoothoot: makeYield(.hp, 1), magikarp: makeYield(.speed, 1)
    ])

    private func makeRow(_ area: String, _ method: String = "Walking", rate: Int, condition: String? = nil) -> EncounterLocation {
        return EncounterLocation(area: area, method: method, minimumLevel: 5, maximumLevel: 8, ratePercent: rate, condition: condition)
    }

    private lazy var locations = PokemonLocations(locationsByGame: [.Platinum: [
        zubat: [makeRow("Cave", rate: 60), makeRow("Forest", rate: 50)],
        geodude: [makeRow("Cave", rate: 40)],
        pikachu: [makeRow("Forest", rate: 50), EncounterLocation(area: "Gift House", method: "Gift", minimumLevel: 5, maximumLevel: 5, ratePercent: 100, condition: nil)],
        ponyta: [makeRow("Field", rate: 30, condition: "During the day")],
        hoothoot: [makeRow("Field", rate: 30, condition: "At night")],
        magikarp: [makeRow("Field", rate: 70), makeRow("Lake", "Old Rod", rate: 100)]
    ]])

    func test_bundledYields_knowWhatEachPokemonGives() {
        let bundled = PokemonBaseStatsLoader.loadEffortYields(from: BundleResourceLoader(bundle: Bundle(for: AppContainer.self)))

        XCTAssertEqual(bundled.findYield(of: 40)[.speed], 1, "Zubat")
        XCTAssertEqual(bundled.findYield(of: 24)[.speed], 2, "Pikachu")
        XCTAssertEqual(bundled.findYield(of: 241)[.hp], 3, "Blissey")
        XCTAssertEqual(bundled.findYield(of: 241).total, 3)
    }

    func test_spots_rankPlacesByTheStatsEVsPerBattle_andLeaveOutGifts() {
        let spots = EffortTrainingSpots.rank(for: .speed, in: .Platinum, locations: locations, yields: yields)

        XCTAssertEqual(spots.first?.area, "Forest")
        XCTAssertEqual(spots.first?.effortPerBattle, 1.5)
        XCTAssertEqual(spots.first?.givingPercent, 100)
        XCTAssertEqual(spots.first?.givers.map { $0.number }, [pikachu, zubat])
        let cave = spots.first { $0.area == "Cave" }
        XCTAssertEqual(cave?.effortPerBattle, 0.6)
        XCTAssertEqual(cave?.givingPercent, 60)
        XCTAssertFalse(spots.contains { $0.area == "Gift House" })
        XCTAssertTrue(spots.contains { $0.area == "Lake" && $0.method == "Old Rod" })
    }

    func test_spots_onlyCountPokemonThatAppearAtTheSameTime() {
        let field = EffortTrainingSpots.rank(for: .speed, in: .Platinum, locations: locations, yields: yields).filter { $0.area == "Field" }
        let duringTheDay = field.first { $0.condition == "During the day" }

        XCTAssertEqual(duringTheDay?.effortPerBattle, 1)
        XCTAssertEqual(duringTheDay?.givers.map { $0.number }, [magikarp, ponyta])
        XCTAssertEqual(field.first { $0.condition == nil }.map { $0.givingPercent }, 77)
    }

    func test_training_listsThePokemonFoundInTheGame_easiestToFindFirst() {
        let pokemon = InMemoryPokemonRepository(names: ["Zubat", "Geodude", "Pikachu", "Ponyta", "Hoothoot", "Magikarp", "Jolteon"])
        let withJolteon = EffortYields(yieldsByNumber: [zubat: makeYield(.speed, 1), pikachu: makeYield(.speed, 2), 6: makeYield(.speed, 2)])
        let training = GetEffortTrainingHandler(pokemonRepository: pokemon, locations: locations, yields: withJolteon).handle(GetEffortTrainingQuery(stat: .speed, game: .Platinum))

        XCTAssertTrue(training.givesEffortValues)
        XCTAssertEqual(training.species.map { $0.name }, ["Zubat", "Pikachu"])
        XCTAssertEqual(training.species.first?.bestPlace, EffortTraining.Place(area: "Cave", method: "Walking", condition: nil, ratePercent: 60))
        XCTAssertEqual(training.spots.first?.givers.map { $0.name }, ["Pikachu", "Zubat"])
    }

    func test_training_inGamesWithoutEVs_showsNothingToTrain() {
        let training = GetEffortTrainingHandler(pokemonRepository: InMemoryPokemonRepository(names: ["Zubat"]), locations: locations, yields: yields)
            .handle(GetEffortTrainingQuery(stat: .speed, game: .Gold))

        XCTAssertFalse(training.givesEffortValues)
        XCTAssertTrue(training.spots.isEmpty && training.species.isEmpty)
        XCTAssertFalse(training.games.contains(.Gold))
        XCTAssertTrue(training.games.contains(.Platinum))
    }

    func test_battleGain_addsPowerItemsBeforeDoublingForPokerusAndTheMachoBrace() {
        let golbat = makeYield(.speed, 2)

        XCTAssertEqual(EffortBattle(opponentYield: golbat, item: .none, hasPokerus: false, generation: 4).calculateGain(), makeYield(.speed, 2))
        XCTAssertEqual(EffortBattle(opponentYield: golbat, item: .powerAnklet, hasPokerus: true, generation: 4).calculateGain(), makeYield(.speed, 12))
        XCTAssertEqual(EffortBattle(opponentYield: golbat, item: .powerAnklet, hasPokerus: false, generation: 7).calculateGain(), makeYield(.speed, 10))
        XCTAssertEqual(EffortBattle(opponentYield: golbat, item: .machoBrace, hasPokerus: true, generation: 3).calculateGain(), makeYield(.speed, 8))
        XCTAssertEqual(EffortBattle(opponentYield: golbat, item: .powerWeight, hasPokerus: false, generation: 6).calculateGain(),
                       EffortValues(values: [4, 0, 0, 0, 0, 2]))
        XCTAssertEqual(EffortItem.findItems(forGeneration: 3), [.none, .machoBrace])
    }

    func test_loggingABattle_addsTheSetupsEVsToTheCatch_andRemembersTheSetup() throws {
        let catches = InMemoryCatchRepository()
        let caught = Catch(number: zubat, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false, caughtDate: nil)
        catches.insert(caught)
        _ = catches.save()
        let store = InMemoryKeyValueStore()
        let pokemon = InMemoryPokemonRepository(names: ["Zubat", "Geodude", "Pikachu"])
        let getSetup = GetEffortBattleSetupHandler(catchRepository: catches, pokemonRepository: pokemon, yields: yields, keyValueStore: store)
        let catchId = CatchID(rawValue: caught.id)
        let log = LogEffortBattleHandler(catchRepository: catches, getSetup: getSetup)
        XCTAssertFalse(log.handle(LogEffortBattleCommand(catchId: catchId)))

        SaveEffortBattleSetupHandler(keyValueStore: store).handle(SaveEffortBattleSetupCommand(catchId: catchId, opponentNumber: pikachu, item: .powerAnklet, hasPokerus: true))
        let setup = try XCTUnwrap(getSetup.handle(GetEffortBattleSetupQuery(catchId: catchId)))
        XCTAssertEqual(setup.opponent?.name, "Pikachu")
        XCTAssertEqual(setup.gain, makeYield(.speed, 12))

        XCTAssertTrue(log.handle(LogEffortBattleCommand(catchId: catchId)))
        XCTAssertTrue(log.handle(LogEffortBattleCommand(catchId: catchId)))
        XCTAssertEqual(catches.get(id: caught.id)?.evs[.speed], 24)
    }

    func test_battlesInGamesWithoutEVs_addNothing() throws {
        let catches = InMemoryCatchRepository()
        let caught = Catch(number: zubat, caughtBall: "poke", game: .Gold, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false, caughtDate: nil)
        catches.insert(caught)
        _ = catches.save()
        let store = InMemoryKeyValueStore()
        let catchId = CatchID(rawValue: caught.id)
        SaveEffortBattleSetupHandler(keyValueStore: store).handle(SaveEffortBattleSetupCommand(catchId: catchId, opponentNumber: zubat, item: .powerAnklet, hasPokerus: false))
        let getSetup = GetEffortBattleSetupHandler(catchRepository: catches, pokemonRepository: InMemoryPokemonRepository(names: ["Zubat"]), yields: yields, keyValueStore: store)

        let setup = try XCTUnwrap(getSetup.handle(GetEffortBattleSetupQuery(catchId: catchId)))
        XCTAssertEqual(setup.item, EffortItem.none)
        XCTAssertTrue(setup.gain.isEmpty)
        XCTAssertFalse(LogEffortBattleHandler(catchRepository: catches, getSetup: getSetup).handle(LogEffortBattleCommand(catchId: catchId)))
    }

    func test_safariAreasBeforeGen5_areCatchOnly_andLeftOutOfTraining() {
        let marsh = EncounterLocation(area: "Great Marsh (Area 1)", method: "Grass or cave", minimumLevel: 22, maximumLevel: 24, ratePercent: 100, condition: nil)
        let johto = EncounterLocation(area: "Johto Safari Zone (Safari Zone Forest)", method: "Grass or cave", minimumLevel: 15, maximumLevel: 17, ratePercent: 100, condition: nil)
        let hoennRemake = EncounterLocation(area: "Safari Zone (SE)", method: "Grass or cave", minimumLevel: 30, maximumLevel: 30, ratePercent: 100, condition: nil)
        let gate = EncounterLocation(area: "Safari Zone Gate", method: "Headbutt", minimumLevel: 10, maximumLevel: 12, ratePercent: 100, condition: nil)

        XCTAssertFalse(marsh.canBeDefeated(in: .Pearl))
        XCTAssertFalse(johto.canBeDefeated(in: .Heartgold))
        XCTAssertTrue(hoennRemake.canBeDefeated(in: .OmegaRuby))
        XCTAssertTrue(gate.canBeDefeated(in: .Heartgold))

        let locations = PokemonLocations(locationsByGame: [.Pearl: [zubat: [marsh, makeRow("Route 201", rate: 30)]]])
        XCTAssertEqual(EffortTrainingSpots.rank(for: .speed, in: .Pearl, locations: locations, yields: yields).map { $0.area }, ["Route 201"])
    }

    func test_slotSwappingSituations_areLeftOut_soRatesMatchTheNaturalTable() {
        let natural = makeRow("Lake Acuity", "Grass or cave", rate: 30)
        let dualSlot = makeRow("Lake Acuity", "Grass or cave", rate: 8, condition: "Emerald in slot 2")
        let swarm = makeRow("Lake Acuity", "Grass or cave", rate: 40, condition: "During a swarm")
        let radar = makeRow("Lake Acuity", "Grass or cave", rate: 10, condition: "Using PokéRadar, in the morning")
        let weather = makeRow("Route 1", "Grass or cave", rate: 20, condition: "During rainy weather")

        XCTAssertTrue(natural.isNaturalEncounter)
        XCTAssertTrue(weather.isNaturalEncounter)
        XCTAssertFalse(dualSlot.isNaturalEncounter)
        XCTAssertFalse(swarm.isNaturalEncounter)
        XCTAssertFalse(radar.isNaturalEncounter)

        let locations = PokemonLocations(locationsByGame: [.Pearl: [pikachu: [dualSlot, swarm], zubat: [natural], geodude: [makeRow("Lake Acuity", "Grass or cave", rate: 70)]]])
        let spots = EffortTrainingSpots.rank(for: .speed, in: .Pearl, locations: locations, yields: yields)
        XCTAssertEqual(spots.map { $0.givers.map { $0.number } }, [[zubat]])
        XCTAssertEqual(spots.first?.givingPercent, 30)
    }

    func test_staticLead_boostsElectricRates_andShrinksTheRest() throws {
        var pikachuRow = makeRow("Power Plant", "Grass or cave", rate: 20)
        pikachuRow.abilityBoosts = [EncounterLocation.AbilityBoost(ability: .staticAbility, ratePercent: 60)]
        let locations = PokemonLocations(locationsByGame: [.Pearl: [pikachu: [pikachuRow], zubat: [makeRow("Power Plant", "Grass or cave", rate: 80)]]])

        XCTAssertEqual(EffortTrainingSpots.findLeads(in: .Pearl, locations: locations), [.staticAbility])
        let plain = try XCTUnwrap(EffortTrainingSpots.rank(for: .speed, in: .Pearl, locations: locations, yields: yields).first)
        let led = try XCTUnwrap(EffortTrainingSpots.rank(for: .speed, in: .Pearl, locations: locations, yields: yields, lead: .staticAbility).first)
        XCTAssertEqual(plain.effortPerBattle, 1.2, accuracy: 0.001)
        XCTAssertEqual(led.effortPerBattle, 1.6, accuracy: 0.001)
        XCTAssertEqual(led.givers.map { $0.sharePercent }, [60, 40])
    }

    func test_pokemonGivingSeveralStats_areLeftOut_likeOnesYouRunFrom() throws {
        let doduo = 6
        let mixed = EffortYields(yieldsByNumber: [zubat: makeYield(.speed, 1), doduo: EffortValues(values: [0, 1, 0, 0, 0, 1])])
        let locations = PokemonLocations(locationsByGame: [.Pearl: [zubat: [makeRow("Route 1", rate: 40)], doduo: [makeRow("Route 1", rate: 60)]]])

        XCTAssertEqual(mixed.findNumbers(givingOnly: .speed), [zubat])
        let spot = try XCTUnwrap(EffortTrainingSpots.rank(for: .speed, in: .Pearl, locations: locations, yields: mixed).first)
        XCTAssertEqual(spot.givers.map { $0.number }, [zubat])
        XCTAssertEqual(spot.givingPercent, 40)

        let training = GetEffortTrainingHandler(pokemonRepository: InMemoryPokemonRepository(names: ["Zubat", "", "", "", "", "", "Doduo"]), locations: locations, yields: mixed)
            .handle(GetEffortTrainingQuery(stat: .speed, game: .Pearl))
        XCTAssertEqual(training.species.map { $0.name }, ["Zubat"])
    }

    func test_trainingStartsInTheGameThePokemonLivesIn_notWhereItWasCaught() throws {
        let catches = InMemoryCatchRepository()
        let caught = Catch(number: zubat, caughtBall: "poke", game: .Pearl, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false, caughtDate: nil)
        catches.insert(caught)
        _ = catches.save()
        let pearl = SaveFile(game: .Pearl)
        let platinum = SaveFile(game: .Platinum)
        let saveFiles = InMemorySaveFileRepository()
        saveFiles.save(pearl)
        saveFiles.save(platinum)
        let placements = InMemoryCatchPlacementRepository()
        placements.save(CatchPlacement(catchId: caught.id, saveFileId: pearl.id, kind: .caught))
        let homeGame = CatchHomeGame(saveFileRepository: saveFiles, catchPlacementRepository: placements)
        let getSetup = GetEffortBattleSetupHandler(catchRepository: catches, pokemonRepository: InMemoryPokemonRepository(names: ["Zubat"]), yields: yields,
                                                   keyValueStore: InMemoryKeyValueStore(), homeGame: homeGame)
        let catchId = CatchID(rawValue: caught.id)
        XCTAssertEqual(getSetup.handle(GetEffortBattleSetupQuery(catchId: catchId))?.game, .Pearl)

        placements.save(CatchPlacement(catchId: caught.id, saveFileId: platinum.id, kind: .moved))
        XCTAssertEqual(getSetup.handle(GetEffortBattleSetupQuery(catchId: catchId))?.game, .Platinum)
        XCTAssertEqual(homeGame.findGame(of: caught), .Platinum)
    }
}
