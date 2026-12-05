import XCTest
@testable import ShinyDex

final class WildEncounterMixTests: XCTestCase {
    private let target = 10, common = 11, rare = 12, fish = 13

    private func makeRow(_ area: String, _ method: String, rate: Int, condition: String? = nil) -> EncounterLocation {
        return EncounterLocation(area: area, method: method, minimumLevel: 2, maximumLevel: 5, ratePercent: rate, condition: condition)
    }

    private lazy var locations = PokemonLocations(locationsByGame: [.Heartgold: [
        target: [makeRow("Route 29", "Grass or cave", rate: 20), makeRow("Route 30", "Grass or cave", rate: 40), makeRow("Route 30", "Good Rod", rate: 10)],
        common: [makeRow("Route 30", "Grass or cave", rate: 50), makeRow("Route 29", "Grass or cave", rate: 80)],
        rare: [makeRow("Route 30", "Grass or cave", rate: 10), makeRow("Route 30", "Gift", rate: 0)],
        fish: [makeRow("Route 30", "Good Rod", rate: 90)]
    ]])

    func test_landMix_usesTheTargetsBestArea_withEachPokemonsRate() throws {
        let mix = try XCTUnwrap(WildEncounterMix.find(for: target, in: .Heartgold, habitat: .land, locations: locations))

        XCTAssertEqual(mix.area, "Route 30")
        XCTAssertEqual(mix.shares, [WildEncounterMix.Share(number: common, ratePercent: 50), WildEncounterMix.Share(number: target, ratePercent: 40),
                                    WildEncounterMix.Share(number: rare, ratePercent: 10)])
    }

    func test_waterMix_onlyUsesFishingRows() throws {
        let mix = try XCTUnwrap(WildEncounterMix.find(for: target, in: .Heartgold, habitat: .water, locations: locations))

        XCTAssertEqual(mix.method, "Good Rod")
        XCTAssertEqual(mix.shares.map { $0.number }, [fish, target])
    }

    func test_noMix_whenThePokemonIsNotFoundInThatHabitat() {
        XCTAssertNil(WildEncounterMix.find(for: fish, in: .Heartgold, habitat: .land, locations: locations))
        XCTAssertNil(WildEncounterMix.find(for: target, in: .Platinum, habitat: .land, locations: locations))
    }

    func test_habitat_keepsHeadbuttRockSmashAndSurfRowsApartFromLand() {
        XCTAssertEqual(WildEncounterMix.findHabitat(of: makeRow("Route 30", "Grass or cave", rate: 10)), .land)
        XCTAssertEqual(WildEncounterMix.findHabitat(of: makeRow("Route 30", "Super Rod (rippling water)", rate: 10)), .water)
        XCTAssertEqual(WildEncounterMix.findHabitat(of: makeRow("Route 30", "Headbutt (normal tree)", rate: 10)), .tree)
        XCTAssertEqual(WildEncounterMix.findHabitat(of: makeRow("Route 30", "Rock Smash", rate: 10)), .rock)
        XCTAssertEqual(WildEncounterMix.findHabitat(of: makeRow("Route 30", "Surfing (rippling water)", rate: 10)), .surf)
    }

    func test_treeRockAndSurfMixes_onlyUseRowsOfTheirOwnMethod() throws {
        let locations = PokemonLocations(locationsByGame: [.Heartgold: [
            target: [makeRow("Route 30", "Grass or cave", rate: 30), makeRow("Route 30", "Headbutt (normal tree)", rate: 20),
                     makeRow("Route 30", "Rock Smash", rate: 10), makeRow("Route 30", "Surfing", rate: 5)],
            common: [makeRow("Route 30", "Headbutt (normal tree)", rate: 80), makeRow("Route 30", "Grass or cave", rate: 70)],
            rare: [makeRow("Route 30", "Rock Smash", rate: 90)],
            fish: [makeRow("Route 30", "Surfing", rate: 95)]
        ]])

        let tree = try XCTUnwrap(WildEncounterMix.find(for: target, in: .Heartgold, habitat: .tree, locations: locations))
        let rock = try XCTUnwrap(WildEncounterMix.find(for: target, in: .Heartgold, habitat: .rock, locations: locations))
        let surf = try XCTUnwrap(WildEncounterMix.find(for: target, in: .Heartgold, habitat: .surf, locations: locations))
        let land = try XCTUnwrap(WildEncounterMix.find(for: target, in: .Heartgold, habitat: .land, locations: locations))

        XCTAssertEqual(tree.shares, [WildEncounterMix.Share(number: common, ratePercent: 80), WildEncounterMix.Share(number: target, ratePercent: 20)])
        XCTAssertEqual(rock.shares, [WildEncounterMix.Share(number: rare, ratePercent: 90), WildEncounterMix.Share(number: target, ratePercent: 10)])
        XCTAssertEqual(surf.shares, [WildEncounterMix.Share(number: fish, ratePercent: 95), WildEncounterMix.Share(number: target, ratePercent: 5)])
        XCTAssertEqual(land.method, "Grass or cave")
    }

    func test_sequence_matchesTheRates_andSpreadsThePokemonOut() {
        let mix = WildEncounterMix(area: "Route 30", method: "Grass or cave", shares: [WildEncounterMix.Share(number: common, ratePercent: 50),
                                                                                      WildEncounterMix.Share(number: target, ratePercent: 40),
                                                                                      WildEncounterMix.Share(number: rare, ratePercent: 10)])
        let sequence = mix.makeSequence(length: 20)

        XCTAssertEqual(sequence.filter { $0 == common }.count, 10)
        XCTAssertEqual(sequence.filter { $0 == target }.count, 8)
        XCTAssertEqual(sequence.filter { $0 == rare }.count, 2)
        XCTAssertEqual(Array(sequence.prefix(2)).sorted(), [target, common].sorted())
        XCTAssertFalse(zip(sequence, sequence.dropFirst()).contains { $0 == rare && $1 == rare })
    }

    func test_repelTrick_dropsLowerLevelPokemon_andUsesTheTargetsRepelRate() {
        let row = EncounterLocation(area: "Route 31", method: "Grass or cave", minimumLevel: 6, maximumLevel: 8, ratePercent: 20, condition: nil,
                                    repelTrick: EncounterLocation.RepelTrick(leadLevel: 7, ratePercent: 60))
        let locations = PokemonLocations(locationsByGame: [.Heartgold: [
            target: [row],
            common: [EncounterLocation(area: "Route 31", method: "Grass or cave", minimumLevel: 2, maximumLevel: 5, ratePercent: 60, condition: nil)],
            rare: [EncounterLocation(area: "Route 31", method: "Grass or cave", minimumLevel: 7, maximumLevel: 9, ratePercent: 20, condition: nil)]
        ]])

        let mix = WildEncounterMix.make(for: target, at: row, using: .repel, in: .Heartgold, locations: locations)

        XCTAssertEqual(mix.shares, [WildEncounterMix.Share(number: target, ratePercent: 60), WildEncounterMix.Share(number: rare, ratePercent: 40)])
    }

    func test_static_boostsEveryElectricPokemon_andTheRestShareWhatIsLeft() {
        let staticBoost = { (rate: Int) in [EncounterLocation.AbilityBoost(ability: .staticAbility, ratePercent: rate)] }
        let row = EncounterLocation(area: "Route 38", method: "Grass or cave", minimumLevel: 2, maximumLevel: 5, ratePercent: 20, condition: nil, abilityBoosts: staticBoost(50))
        let locations = PokemonLocations(locationsByGame: [.Heartgold: [
            target: [row],
            rare: [EncounterLocation(area: "Route 38", method: "Grass or cave", minimumLevel: 2, maximumLevel: 5, ratePercent: 10, condition: nil, abilityBoosts: staticBoost(30))],
            common: [EncounterLocation(area: "Route 38", method: "Grass or cave", minimumLevel: 2, maximumLevel: 5, ratePercent: 70, condition: nil)]
        ]])

        let mix = WildEncounterMix.make(for: target, at: row, using: .staticAbility, in: .Heartgold, locations: locations)

        XCTAssertEqual(mix.shares, [WildEncounterMix.Share(number: target, ratePercent: 50), WildEncounterMix.Share(number: rare, ratePercent: 30),
                                    WildEncounterMix.Share(number: common, ratePercent: 20)])
        XCTAssertEqual(WildEncounterMix.findTechniques(at: row), [.staticAbility])
    }
}
