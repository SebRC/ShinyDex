import XCTest
@testable import ShinyDex

final class SafariZoneTests: XCTestCase {
    private let rattata = 18, abra = 62, girafarig = 202, stantler = 233, shinx = 402
    private var resources: BundleResourceLoader!
    private var encounters: SafariZoneEncounters!
    private var pokemon: InMemoryPokemonRepository!
    private var store: InMemoryKeyValueStore!

    override func setUp() {
        super.setUp()
        resources = BundleResourceLoader(bundle: Bundle(for: AppContainer.self))
        encounters = SafariZoneEncountersLoader.load(from: resources)
        pokemon = InMemoryPokemonRepository(names: resources.loadLines(ofTextResource: "allGens"))
        store = InMemoryKeyValueStore()
    }

    private func update(_ change: UpdateSafariZoneCommand.Change) {
        UpdateSafariZoneHandler(keyValueStore: store).handle(UpdateSafariZoneCommand(change: change))
    }

    private func getOverview() -> SafariZoneOverview {
        return GetSafariZoneHandler(keyValueStore: store, pokemonRepository: pokemon, encounters: encounters).handle(GetSafariZoneQuery())
    }

    private func getArea(slot: Int) throws -> SafariAreaDetails {
        return try XCTUnwrap(GetSafariAreaHandler(keyValueStore: store, pokemonRepository: pokemon, encounters: encounters).handle(GetSafariAreaQuery(slot: slot)))
    }

    func test_objectPoints_growWithDays_atEachTypesOwnPace() {
        XCTAssertEqual(SafariObjectPoints.findPointsPerObject(of: .plains, afterDays: 0), 1)
        XCTAssertEqual(SafariObjectPoints.findPointsPerObject(of: .plains, afterDays: 10), 2)
        XCTAssertEqual(SafariObjectPoints.findPointsPerObject(of: .forest, afterDays: 19), 1)
        XCTAssertEqual(SafariObjectPoints.findPointsPerObject(of: .forest, afterDays: 20), 2)
        XCTAssertEqual(SafariObjectPoints.findPointsPerObject(of: .peak, afterDays: 30), 2)
        XCTAssertEqual(SafariObjectPoints.findPointsPerObject(of: .water, afterDays: 39), 1)
        XCTAssertEqual(SafariObjectPoints.findPointsPerObject(of: .water, afterDays: 249), 6)
        XCTAssertEqual(SafariObjectPoints.findPointsPerObject(of: .water, afterDays: 255), 7)
        XCTAssertEqual(SafariObjectPoints.findDaysUntilNextPoint(of: .plains, afterDays: 3), 7)
        XCTAssertNil(SafariObjectPoints.findDaysUntilNextPoint(of: .plains, afterDays: 255))
        XCTAssertEqual(SafariObjectPoints.findObjectsNeeded(for: 10, of: .plains, afterDays: 10), 5)
    }

    func test_objectGuide_groupsEachObjectUnderItsType_andListsWhenObjectsGrowInWorth() throws {
        let guide = GetSafariObjectGuideHandler().handle(GetSafariObjectGuideQuery())

        XCTAssertEqual(guide.groups.map { $0.objects.count }, [3, 3, 3, 3])
        XCTAssertEqual(guide.groups.first { $0.type == .peak }?.objects, [.smallRock, .bigRock, .mossyRock])
        let forest = try XCTUnwrap(guide.groups.first { $0.type == .forest })
        XCTAssertEqual(forest.worthChanges.map { $0.days }, [20, 60, 110, 160, 210, 250])
        XCTAssertEqual(forest.worthChanges.map { $0.pointsPerObject }, [2, 3, 4, 5, 6, 7])
        XCTAssertEqual(guide.groups.first { $0.type == .plains }?.worthChanges.first?.days, 10)
    }

    func test_startingZone_showsThePlainsBaseTable_withEverySlotWorthTenPercent() {
        let plains = getOverview().slots[0]

        XCTAssertEqual(plains.area, .plains)
        XCTAssertEqual(plains.encounters.map { $0.number }, [rattata, abra, girafarig, 234])
        XCTAssertEqual(plains.encounters.map { $0.percent.rounded() }, [30, 30, 30, 10])
        XCTAssertEqual(plains.encounters.reduce(0) { $0 + $1.percent }, 100, accuracy: 0.001)
        XCTAssertEqual(plains.relativeSpeed, 1, accuracy: 0.001)
        XCTAssertFalse(plains.encounters.contains { $0.isBonus })
    }

    func test_placedObjects_unlockBonusPokemon_thatTakeTheFirstSlots() throws {
        update(.objectCount(3, type: .plains, slot: 0))

        let plains = try getArea(slot: 0)
        XCTAssertEqual(plains.points[.plains], 3)
        let bonus = try XCTUnwrap(plains.encounters.first)
        XCTAssertEqual([bonus.number, bonus.minLevel], [girafarig, 40])
        XCTAssertEqual(bonus.percent, 10, accuracy: 0.001)
        XCTAssertTrue(bonus.isBonus)
        XCTAssertEqual(plains.encounters.first { $0.number == girafarig && !$0.isBonus }?.percent.rounded(), 30)
        XCTAssertEqual(plains.encounters.first { $0.number == rattata }?.percent.rounded(), 20)

        update(.timeOfDay(.night))
        XCTAssertEqual(try getArea(slot: 0).encounters.first { $0.isBonus }?.number, stantler)
    }

    func test_lockedBonuses_sayHowManyObjectsAreNeeded_whichDropsAsDaysPass() throws {
        let shinx = try XCTUnwrap(try getArea(slot: 0).lockedBonuses.first { $0.number == self.shinx })
        XCTAssertEqual(shinx.requirements, [SafariRequirement(type: .plains, points: 10, currentPoints: 0, objectsNeeded: 10, currentObjects: 0)])

        update(.days(10, slot: 0))
        XCTAssertEqual(try getArea(slot: 0).lockedBonuses.first { $0.number == self.shinx }?.requirements.first?.objectsNeeded, 5)

        update(.objectCount(5, type: .plains, slot: 0))
        XCTAssertFalse(try getArea(slot: 0).lockedBonuses.contains { $0.number == self.shinx })
        XCTAssertTrue(try getArea(slot: 0).encounters.contains { $0.number == self.shinx && $0.isBonus })
    }

    func test_waterMethods_onlyShowInAreasWithWater() throws {
        update(.method(.surfing))

        let overview = getOverview()
        XCTAssertEqual(overview.slots.first { $0.area == .plains }?.encounters, [])
        XCTAssertFalse(overview.slots.first { $0.area == .meadow }?.encounters.isEmpty ?? true)
        XCTAssertFalse(try getArea(slot: 0).hasWater)
    }

    func test_objectCounts_areCappedAtThirtyPerArea() throws {
        update(.objectCount(25, type: .peak, slot: 3))
        update(.objectCount(10, type: .water, slot: 3))

        let peak = try getArea(slot: 3)
        XCTAssertEqual(peak.objectCount, 30)
        XCTAssertEqual(peak.objectCounts[.water], 5)
    }

    func test_placingAnArea_swapsWithItsSlot_andKeepsEachAreasSetup() throws {
        update(.objectCount(4, type: .forest, slot: 0))
        update(.days(40, slot: 0))
        update(.place(.desert, slot: 0))
        XCTAssertEqual(try getArea(slot: 0).area, .desert)
        XCTAssertEqual(try getArea(slot: 0).objectCount, 0)

        update(.place(.plains, slot: 1))
        let plains = try getArea(slot: 1)
        XCTAssertEqual(plains.area, .plains)
        XCTAssertEqual(plains.objectCounts[.forest], 4)
        XCTAssertEqual(plains.days, 40)

        update(.place(.desert, slot: 1))
        XCTAssertEqual(getOverview().slots.map { $0.area }.prefix(2), [.plains, .desert])
    }

    func test_repelTrick_blocksSlotsBelowTheLeadsLevel_andSlowsEncountersDown() throws {
        update(.leadLevel(17))
        update(.repel(true))

        let plains = try getArea(slot: 0)
        XCTAssertEqual(plains.relativeSpeed, 0.4, accuracy: 0.001)
        XCTAssertEqual(plains.encounters.map { $0.percent.rounded() }, [25, 25, 25, 25])
        XCTAssertEqual(plains.encounters.first { $0.number == rattata }?.basePercent ?? 0, 30, accuracy: 0.001)
        XCTAssertEqual(plains.encounters.first { $0.number == rattata }?.minLevel, 17)

        update(.leadLevel(18))
        XCTAssertEqual(try getArea(slot: 0).relativeSpeed, 0)
        XCTAssertTrue(try getArea(slot: 0).encounters.allSatisfy { $0.isBlocked })
    }

    func test_repelOptions_listOnlyTheLevelsThatChangeWhatShowsUp() throws {
        update(.objectCount(3, type: .plains, slot: 0))

        let options = try getArea(slot: 0).repelOptions
        XCTAssertEqual(options.map { $0.level }, [16, 17, 40])
        XCTAssertEqual(options.map { ($0.relativeSpeed * 10).rounded() / 10 }, [0.8, 0.5, 0.1])
        XCTAssertEqual(options.last?.remaining.map { $0.number }, [girafarig])
        XCTAssertFalse(options.contains { $0.isSelected })

        update(.repelTrick(level: 17))
        XCTAssertEqual(try getArea(slot: 0).repelOptions.filter { $0.isSelected }.map { $0.level }, [17])
        XCTAssertTrue(try getArea(slot: 0).lead.usesRepel)

        update(.method(.oldRod))
        XCTAssertEqual(try getArea(slot: 1).repelOptions, [])
    }

    func test_repel_doesNotAffectFishing() throws {
        update(.leadLevel(100))
        update(.repel(true))
        update(.method(.superRod))

        XCTAssertEqual(try getArea(slot: 1).relativeSpeed, 1, accuracy: 0.001)
    }

    func test_magnetPull_drawsHalfOfAllEncountersToSteelSlots() throws {
        update(.leadAbility(.magnetPull))

        let peak = try getArea(slot: 3)
        let magnemite = try XCTUnwrap(peak.encounters.first { $0.name == "Magnemite" })
        XCTAssertEqual(magnemite.basePercent, 20, accuracy: 0.001)
        XCTAssertEqual(magnemite.percent, 43.333, accuracy: 0.001)
        XCTAssertEqual(peak.encounters.first { $0.name == "Magneton" }?.percent ?? 0, 21.667, accuracy: 0.001)
        XCTAssertEqual(peak.encounters.first { $0.name == "Magmar" }?.percent ?? 0, 5, accuracy: 0.001)
        XCTAssertEqual(try getArea(slot: 0).encounters.first { $0.number == rattata }?.percent ?? 0, 30, accuracy: 0.001)
    }

    func test_pressureWithRepel_pushesEncountersToTheHighestLevel_soMorePassTheRepel() throws {
        update(.leadLevel(17))
        update(.repel(true))
        update(.leadAbility(.higherLevels))

        let plains = try getArea(slot: 0)
        XCTAssertEqual(plains.relativeSpeed, 0.7, accuracy: 0.001)
        XCTAssertEqual(plains.encounters.first { $0.number == rattata }?.percent ?? 0, 200 / 7, accuracy: 0.001)
        XCTAssertEqual(plains.encounters.first { $0.number == 234 }?.percent ?? 0, 100 / 7, accuracy: 0.001)
    }

    func test_intimidate_skipsHalfOfMuchWeakerPokemon_andRateAbilitiesChangeTheSpeed() throws {
        update(.leadLevel(22))
        update(.leadAbility(.skipsWeakerPokemon))
        XCTAssertEqual(try getArea(slot: 0).relativeSpeed, 0.5, accuracy: 0.001)

        update(.leadAbility(.doublesEncounters))
        XCTAssertEqual(try getArea(slot: 0).relativeSpeed, 2, accuracy: 0.001)
        update(.method(.oldRod))
        XCTAssertEqual(try getArea(slot: 1).relativeSpeed, 1, accuracy: 0.001)
        update(.leadAbility(.doublesBites))
        XCTAssertEqual(try getArea(slot: 1).relativeSpeed, 2, accuracy: 0.001)
    }

    func test_savedPlansFromBeforeTheLeadExisted_stillLoad() {
        store.setString(#"{"layout":[1,0,2,3,4,5],"timeOfDay":2}"#, forKey: SafariZoneKeys.plan)

        let overview = getOverview()
        XCTAssertEqual(overview.slots.first?.area, .meadow)
        XCTAssertEqual(overview.timeOfDay, .night)
        XCTAssertEqual(overview.lead, SafariLead())
    }

    func test_reset_restoresTheStartingZone() {
        update(.place(.desert, slot: 0))
        update(.method(.superRod))

        update(.reset)

        let overview = getOverview()
        XCTAssertEqual(overview.slots.map { $0.area }, SafariZonePlan.starting.layout)
        XCTAssertEqual(overview.method, .walking)
    }
}
