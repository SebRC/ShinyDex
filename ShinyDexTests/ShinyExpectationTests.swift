import XCTest
@testable import ShinyDex

final class ShinyExpectationTests: XCTestCase {
    private let target = 10, common = 11, rare = 12, fish = 13
    private let odds = OddsService()
    private let day = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeRow(_ area: String, _ method: String = "Grass or cave", rate: Int, condition: String? = nil,
                         repelTrick: EncounterLocation.RepelTrick? = nil, maximumLevel: Int = 5) -> EncounterLocation {
        return EncounterLocation(area: area, method: method, minimumLevel: 2, maximumLevel: maximumLevel, ratePercent: rate, condition: condition, repelTrick: repelTrick)
    }

    private func makeSuggester(_ locationsByGame: [Games: [Int: [EncounterLocation]]]) -> HuntSuggester {
        return HuntSuggester(locations: PokemonLocations(locationsByGame: locationsByGame), availability: GameAvailability(), evolutions: Evolutions(evolvesFrom: []),
                             catchData: PokemonCatchData(profilesByNumber: [:]), odds: odds)
    }

    private func makeMix(_ shares: [(Int, Int)]) -> WildEncounterMix {
        return WildEncounterMix(area: "Route 30", method: "Grass or cave", shares: shares.map { WildEncounterMix.Share(number: $0.0, ratePercent: $0.1) })
    }

    // MARK: Expectation

    func test_expectedEncounters_divideTheOddsByTheTargetsShare() throws {
        let expectation = try XCTUnwrap(ShinyExpectation(mix: makeMix([(common, 75), (target, 25)]), target: target, shinyOdds: 4096))

        XCTAssertEqual(expectation.targetSharePercent, 25)
        XCTAssertEqual(expectation.expectedEncounters, 16384)
        XCTAssertEqual(expectation.expectedPhases, 3, accuracy: 0.0001)
    }

    func test_onlyTarget_meansOddsAndNoPhases() throws {
        let expectation = try XCTUnwrap(ShinyExpectation(mix: makeMix([(target, 100)]), target: target, shinyOdds: 8192))

        XCTAssertEqual(expectation.expectedEncounters, 8192)
        XCTAssertEqual(expectation.expectedPhases, 0, accuracy: 0.0001)
    }

    func test_overlappingRatesAboveAHundred_areScaledToTheirTotal() throws {
        let expectation = try XCTUnwrap(ShinyExpectation(mix: makeMix([(common, 90), (target, 30)]), target: target, shinyOdds: 4096))

        XCTAssertEqual(expectation.targetSharePercent, 25, accuracy: 0.0001)
        XCTAssertEqual(expectation.expectedPhases, 3, accuracy: 0.0001)
    }

    func test_missingRates_countAsOtherEncounters() throws {
        let expectation = try XCTUnwrap(ShinyExpectation(mix: makeMix([(common, 30), (target, 20)]), target: target, shinyOdds: 1000))

        XCTAssertEqual(expectation.expectedEncounters, 5000)
        XCTAssertEqual(expectation.expectedPhases, 4, accuracy: 0.0001)
    }

    func test_noExpectation_whenTheTargetIsNotInTheMix() {
        XCTAssertNil(ShinyExpectation(mix: makeMix([(common, 100)]), target: target, shinyOdds: 4096))
    }

    // MARK: Ranking

    func test_rankPlaces_putsTheFewestExpectedEncountersFirst_oncePerArea() {
        let suggester = makeSuggester([.Heartgold: [
            target: [makeRow("Route 29", rate: 20), makeRow("Route 30", rate: 40), makeRow("Route 30", rate: 30, condition: "At night")],
            common: [makeRow("Route 29", rate: 80), makeRow("Route 30", rate: 60)]
        ]])

        let places = suggester.rankPlaces(for: target, in: [.Heartgold], mode: .fullOdds)

        XCTAssertEqual(places.map { $0.location.area }, ["Route 30", "Route 29"])
        XCTAssertEqual(places.first?.location.condition, nil)
        XCTAssertEqual(places.first?.expectation.expectedEncounters, 20480)
    }

    func test_rankPlaces_picksTheTechniqueThatHelpsMost() throws {
        let repel = EncounterLocation.RepelTrick(leadLevel: 6, ratePercent: 100)
        let suggester = makeSuggester([.Heartgold: [
            target: [makeRow("Route 30", rate: 30, repelTrick: repel, maximumLevel: 7)],
            common: [makeRow("Route 30", rate: 70, maximumLevel: 4)]
        ]])

        let place = try XCTUnwrap(suggester.rankPlaces(for: target, in: [.Heartgold], mode: .fullOdds).first)

        XCTAssertEqual(place.technique, .repel)
        XCTAssertEqual(place.expectation.expectedEncounters, 8192)
        XCTAssertEqual(place.expectation.expectedPhases, 0, accuracy: 0.0001)
    }

    func test_rankPlaces_onlyLooksInTheGivenGames() {
        let suggester = makeSuggester([
            .Heartgold: [target: [makeRow("Route 30", rate: 100)]],
            .X: [target: [makeRow("Route 2", rate: 10)]]
        ])

        XCTAssertEqual(suggester.rankPlaces(for: target, in: [.X], mode: .fullOdds).map { $0.game }, [.X])
    }

    func test_bestOdds_usesTheShinyCharmAndChainFishing_whereTheGameHasThem() throws {
        let suggester = makeSuggester([.X: [target: [makeRow("Route 3", "Good Rod", rate: 50)], fish: [makeRow("Route 3", "Good Rod", rate: 50)]]])

        let place = try XCTUnwrap(suggester.rankPlaces(for: target, in: [.X], mode: .bestOdds).first)

        let chainFishing = HuntConfiguration(game: .X, generation: 6, huntMethod: .ChainFishing, isShinyCharmActive: true)
        XCTAssertEqual(place.configuration.huntMethod, .ChainFishing)
        XCTAssertTrue(place.configuration.isShinyCharmActive)
        XCTAssertEqual(place.expectation.shinyOdds, odds.getShinyOdds(configuration: chainFishing, chain: chainFishing.chainForBestOdds))
        XCTAssertEqual(place.expectation.expectedEncounters, place.expectation.shinyOdds * 2)
    }

    func test_fullOddsOnlyScope_turnsBestOddsIntoFullOdds() {
        let fullOddsOnly = ActiveHuntingScope(scope: HuntingScope(mode: .everything, isFullOddsOnly: true), ownedGames: [])

        XCTAssertEqual(HuntSuggestionMode.bestOdds.limited(to: fullOddsOnly), .fullOdds)
        XCTAssertEqual(HuntSuggestionMode.bestOdds.limited(to: ActiveHuntingScope(scope: .everything, ownedGames: [])), .bestOdds)
    }

    // MARK: Handlers

    private func makePlacesHandler(owning games: [Games], locationsByGame: [Games: [Int: [EncounterLocation]]]) -> GetHuntPlacesHandler {
        let saveFiles = InMemorySaveFileRepository()
        games.forEach { saveFiles.save(SaveFile(game: $0, createdDate: day)) }
        let reader = HuntingScopeReader(keyValueStore: InMemoryKeyValueStore(), saveFileRepository: saveFiles)
        let suggester = makeSuggester(locationsByGame)
        let finder = ShinyExpectationFinder(suggester: suggester, scopeReader: reader, getMode: GetHuntSuggestionModeHandler(keyValueStore: InMemoryKeyValueStore()))
        return GetHuntPlacesHandler(suggester: suggester, scopeReader: reader, expectationFinder: finder)
    }

    func test_huntPlaces_onlyComeFromOwnedGames() {
        let handler = makePlacesHandler(owning: [.X], locationsByGame: [
            .Heartgold: [target: [makeRow("Route 30", rate: 100)]],
            .X: [target: [makeRow("Route 2", rate: 10)]]
        ])

        let places = handler.handle(GetHuntPlacesQuery(number: target))

        XCTAssertTrue(places.isLimitedToOwnedGames)
        XCTAssertTrue(places.isFullOdds)
        XCTAssertEqual(places.places.map { $0.game }, [.X])
        XCTAssertEqual(places.places.first?.expectation.expectedEncounters, 40960)
    }

    func test_huntPlaces_useEveryGameInScope_withoutSaveFiles() {
        let handler = makePlacesHandler(owning: [], locationsByGame: [
            .Heartgold: [target: [makeRow("Route 30", rate: 100)]],
            .X: [target: [makeRow("Route 2", rate: 10)]]
        ])

        let places = handler.handle(GetHuntPlacesQuery(number: target))

        XCTAssertFalse(places.isLimitedToOwnedGames)
        XCTAssertEqual(places.places.map { $0.game }, [.Heartgold, .X])
    }

    func test_huntPlaces_fallBackToEveryGameInScope_whenOwnedGamesHaveNoWildSpots() {
        let handler = makePlacesHandler(owning: [.Scarlet], locationsByGame: [.Heartgold: [target: [makeRow("Route 30", rate: 100)]]])

        let places = handler.handle(GetHuntPlacesQuery(number: target))

        XCTAssertFalse(places.isLimitedToOwnedGames)
        XCTAssertTrue(places.hasOwnedGames)
        XCTAssertEqual(places.places.map { $0.game }, [.Heartgold])
    }

    func test_areaNeighbours_includeTheExpectationForTheChosenSetup() throws {
        let locations = PokemonLocations(locationsByGame: [.Heartgold: [target: [makeRow("Route 30", rate: 25)], common: [makeRow("Route 30", rate: 75)]]])
        let reader = HuntingScopeReader(keyValueStore: InMemoryKeyValueStore(), saveFileRepository: InMemorySaveFileRepository())
        let finder = ShinyExpectationFinder(suggester: makeSuggester([.Heartgold: [target: [makeRow("Route 30", rate: 25)], common: [makeRow("Route 30", rate: 75)]]]),
                                            scopeReader: reader, getMode: GetHuntSuggestionModeHandler(keyValueStore: InMemoryKeyValueStore()))
        let handler = GetLocationNeighboursHandler(pokemonRepository: InMemoryPokemonRepository(names: Array(repeating: "Mon", count: 20)), locations: locations,
                                                   expectationFinder: finder)

        let result = try XCTUnwrap(handler.handle(GetLocationNeighboursQuery(number: target, game: .Heartgold, area: "Route 30", method: "Grass or cave", condition: nil)))

        XCTAssertEqual(result.expectation?.expectedEncounters, 32768)
        XCTAssertEqual(result.expectation?.expectedPhases ?? 0, 3, accuracy: 0.0001)
        XCTAssertEqual(result.expectation?.isShinyCharmActive, false)
    }
}
