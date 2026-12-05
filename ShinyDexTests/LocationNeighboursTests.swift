import XCTest
@testable import ShinyDex

final class LocationNeighboursTests: XCTestCase {
    private let rattata = 18, magikarp = 128, tentacool = 71, qwilfish = 210, wooper = 193, bellsprout = 68, mareep = 178, hoppip = 186, zubat = 40
    private var getNeighbours: GetLocationNeighboursHandler!

    override func setUp() {
        super.setUp()
        let resources = BundleResourceLoader(bundle: Bundle(for: AppContainer.self))
        getNeighbours = GetLocationNeighboursHandler(pokemonRepository: InMemoryPokemonRepository(names: resources.loadLines(ofTextResource: "allGens")),
                                                     locations: PokemonLocationsLoader.load(from: resources))
    }

    func test_condition_splitsTimeOfDayFromTheSituation() {
        XCTAssertEqual(EncounterCondition("During the day or in the morning").times, [.morning, .day])
        XCTAssertEqual(EncounterCondition("Hoenn radio, at night").times, [.night])
        XCTAssertEqual(EncounterCondition("Hoenn radio, at night").situation, "hoenn radio")
        XCTAssertEqual(EncounterCondition(nil).times, Set(EncounterCondition.TimeOfDay.allCases))
        XCTAssertTrue(EncounterCondition(nil).canHappen(alongside: EncounterCondition("At night")))
        XCTAssertFalse(EncounterCondition("During a swarm").canHappen(alongside: EncounterCondition(nil)))
        XCTAssertFalse(EncounterCondition("At night").canHappen(alongside: EncounterCondition("In the morning")))
    }

    func test_neighbours_shareTheSpotAndMethod_andLeaveOutOtherSituations() throws {
        let result = try XCTUnwrap(getNeighbours.handle(GetLocationNeighboursQuery(number: magikarp, game: .Heartgold, area: "Route 32", method: "Good Rod", condition: nil)))

        XCTAssertEqual(result.target.ratePercent, 40)
        XCTAssertEqual(result.neighbours.map { $0.number }, [tentacool, qwilfish])
        XCTAssertEqual(result.neighbours.map { $0.ratePercent }, [55, 5])
    }

    func test_neighbours_onlyIncludeSpeciesThatCanAppearAtTheTargetsTimeOfDay() throws {
        let result = try XCTUnwrap(getNeighbours.handle(GetLocationNeighboursQuery(number: rattata, game: .Heartgold, area: "Route 32", method: "Grass or cave",
                                                                                    condition: "During the day")))

        XCTAssertEqual(result.neighbours.map { $0.number }, [wooper, bellsprout, mareep, hoppip, zubat])
        XCTAssertFalse(result.neighbours.contains { $0.condition == "At night" })
    }

    func test_neighboursBelowTheRepelTrickLead_areMarkedAsCleared_andListedLast() throws {
        let target = EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 20, maximumLevel: 22, ratePercent: 20, condition: nil,
                                       repelTrick: EncounterLocation.RepelTrick(leadLevel: 20, ratePercent: 50))
        let weaker = EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 15, maximumLevel: 18, ratePercent: 60, condition: nil)
        let stronger = EncounterLocation(area: "Route 1", method: "Grass or cave", minimumLevel: 20, maximumLevel: 21, ratePercent: 20, condition: nil)
        let elsewhere = EncounterLocation(area: "Route 2", method: "Grass or cave", minimumLevel: 5, maximumLevel: 5, ratePercent: 100, condition: nil)
        let handler = GetLocationNeighboursHandler(pokemonRepository: InMemoryPokemonRepository(names: ["Pidgey", "Rattata", "Spearow", "Ekans"]),
                                                   locations: PokemonLocations(locationsByGame: [.Heartgold: [0: [target], 1: [weaker], 2: [stronger], 3: [elsewhere]]]))

        let plain = try XCTUnwrap(handler.handle(GetLocationNeighboursQuery(number: 0, game: .Heartgold, area: "Route 1", method: "Grass or cave", condition: nil)))
        let result = try XCTUnwrap(handler.handle(GetLocationNeighboursQuery(number: 0, game: .Heartgold, area: "Route 1", method: "Grass or cave", condition: nil,
                                                                              technique: .repel)))

        XCTAssertNil(plain.repelLeadLevel)
        XCTAssertEqual(plain.neighbours.map { $0.ratePercent }, [60, 20])
        XCTAssertEqual(result.repelLeadLevel, 20)
        XCTAssertEqual(result.technique, .repel)
        XCTAssertEqual(result.target.ratePercent, 50)
        XCTAssertEqual(result.neighbours.map { $0.name }, ["Spearow", "Rattata"])
        XCTAssertEqual(result.neighbours.map { $0.ratePercent }, [50, 0])
        XCTAssertEqual(result.neighbours.map { $0.isClearedByRepel }, [false, true])
        XCTAssertEqual(result.setups.map { $0.techniques.map { $0.technique } }, [[.repel]])
    }

    func test_unknownLocations_returnNothing() {
        XCTAssertNil(getNeighbours.handle(GetLocationNeighboursQuery(number: rattata, game: .Heartgold, area: "Nowhere", method: "Grass or cave", condition: nil)))
    }
}
