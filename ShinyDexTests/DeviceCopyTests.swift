import XCTest
@testable import ShinyDex

final class DeviceCopyTests: XCTestCase {
    private var pokemon: InMemoryPokemonRepository!
    private var catches: InMemoryCatchRepository!
    private var finder: StubNearbyDeviceFinder!
    private var keyValueStore: InMemoryKeyValueStore!
    private var backups: RecordingBackupRepository!
    private let mac = NearbyDevice(id: "Mac mini", name: "Mac mini")
    private let copyDate = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: ["Bulbasaur", "Ivysaur", "Venusaur"])
        catches = InMemoryCatchRepository()
        finder = StubNearbyDeviceFinder()
        keyValueStore = InMemoryKeyValueStore()
        backups = RecordingBackupRepository()
    }

    private func exportBackup() throws -> Data {
        return try ExportBackupHandler(pokemonRepository: pokemon, catchRepository: catches, huntRepository: InMemoryHuntRepository(), journeyRepository: InMemoryJourneyRepository(),
                                       bingoBoardRepository: InMemoryBingoBoardRepository(), moveRepository: InMemoryMoveRepository(), ledgerRepository: InMemoryEncounterLedgerRepository(),
                                       yearlyGoalRepository: InMemoryYearlyGoalRepository(), dailyEncountersRepository: InMemoryDailyEncountersRepository(), teamRepository: InMemoryTeamRepository(),
                                       saveFileRepository: InMemorySaveFileRepository(), catchPlacementRepository: InMemoryCatchPlacementRepository(), photoRepository: InMemoryPhotoRepository(), unownChallengeRepository: InMemoryUnownChallengeRepository(),
                                       appliedRoundEventsRepository: InMemoryAppliedRoundEventsRepository(), keyValueStore: InMemoryKeyValueStore())
            .handle(ExportBackupQuery()).data
    }

    private func makePreviewHandler() -> PreviewCopyFromDeviceHandler {
        return PreviewCopyFromDeviceHandler(finder: finder, catchRepository: catches, pokemonRepository: pokemon, getBackupSummary: GetBackupSummaryHandler())
    }

    private func preview() throws -> DeviceCopyPreview {
        var result: Result<DeviceCopyPreview, Error>?
        makePreviewHandler().handle(PreviewCopyFromDeviceCommand(device: mac) { result = $0 })
        return try XCTUnwrap(result).get()
    }

    private func makeCatch(number: Int) -> Catch {
        return Catch(number: number, caughtBall: "poke", game: .Scarlet, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false, caughtDate: copyDate, isFailed: false)
    }

    private func addCatch(_ caught: Catch) {
        catches.insert(caught)
        _ = catches.save()
    }

    private func setEncounters(_ encounters: Int, forPokemonAt index: Int) {
        let changed = pokemon.getAll()[index]
        changed.encounters = encounters
        pokemon.save(changed)
    }

    // MARK: Replacement loss

    func testLossCountsCatchesOnlyOnThisDevice() {
        let shared = UUID()
        let loss = ReplacementLoss.calculate(currentCatchIds: [shared, UUID(), UUID()], incomingCatchIds: [shared, UUID()],
                                             currentEncountersByNumber: [:], incomingEncountersByNumber: [:])

        XCTAssertEqual(loss, ReplacementLoss(catchCount: 2, encounterCount: 0))
    }

    func testLossCountsOnlyEncountersThisDeviceIsAheadBy() {
        let loss = ReplacementLoss.calculate(currentCatchIds: [], incomingCatchIds: [],
                                             currentEncountersByNumber: [1: 500, 2: 100, 3: 40], incomingEncountersByNumber: [1: 450, 2: 300])

        XCTAssertEqual(loss.encounterCount, 90)
        XCTAssertFalse(loss.isEmpty)
    }

    func testNoLossWhenIncomingDataIsAhead() {
        let loss = ReplacementLoss.calculate(currentCatchIds: [], incomingCatchIds: [UUID()],
                                             currentEncountersByNumber: [1: 10], incomingEncountersByNumber: [1: 25])

        XCTAssertTrue(loss.isEmpty)
    }

    // MARK: Preview

    func testPreviewOfAheadDeviceLosesNothing() throws {
        addCatch(makeCatch(number: 1))
        setEncounters(200, forPokemonAt: 0)
        finder.dataByDeviceId[mac.id] = try exportBackup()
        setEncounters(150, forPokemonAt: 0)

        let preview = try preview()

        XCTAssertEqual(preview.deviceName, "Mac mini")
        XCTAssertEqual(preview.summary.catchCount, 1)
        XCTAssertFalse(preview.losesData)
    }

    func testPreviewWarnsAboutCatchesAndEncountersOnlyOnThisDevice() throws {
        setEncounters(100, forPokemonAt: 1)
        finder.dataByDeviceId[mac.id] = try exportBackup()
        addCatch(makeCatch(number: 2))
        setEncounters(160, forPokemonAt: 1)

        let preview = try preview()

        XCTAssertEqual(preview.lostCatchCount, 1)
        XCTAssertEqual(preview.lostEncounterCount, 60)
        XCTAssertTrue(preview.losesData)
    }

    func testPreviewFailsWhenDeviceIsGone() {
        var result: Result<DeviceCopyPreview, Error>?
        makePreviewHandler().handle(PreviewCopyFromDeviceCommand(device: mac) { result = $0 })

        XCTAssertThrowsError(try XCTUnwrap(result).get())
    }

    // MARK: Copy and status

    func testCopyRestoresDataAndRemembersTheDevice() throws {
        addCatch(makeCatch(number: 3))
        let data = try exportBackup()
        let copy = CopyDataFromDeviceHandler(restoreBackup: RestoreBackupHandler(backupRepository: backups, pokemonRepository: pokemon, appliedRoundEventsRepository: InMemoryAppliedRoundEventsRepository(), keyValueStore: keyValueStore),
                                             keyValueStore: keyValueStore, makeCurrentDate: { self.copyDate })

        try copy.handle(CopyDataFromDeviceCommand(deviceName: mac.name, data: data))

        XCTAssertEqual(backups.restored?.catches.count, 1)
        XCTAssertEqual(GetDeviceCopyStatusHandler(keyValueStore: keyValueStore).handle(GetDeviceCopyStatusQuery()),
                       DeviceCopyStatus(lastCopyDeviceName: "Mac mini", lastCopyDate: copyDate))
    }

    func testFailedCopyKeepsTheLastCopyStatus() {
        backups.failsToRestore = true
        let copy = CopyDataFromDeviceHandler(restoreBackup: RestoreBackupHandler(backupRepository: backups, pokemonRepository: pokemon, appliedRoundEventsRepository: InMemoryAppliedRoundEventsRepository(), keyValueStore: keyValueStore), keyValueStore: keyValueStore)

        XCTAssertThrowsError(try copy.handle(CopyDataFromDeviceCommand(deviceName: mac.name, data: try exportBackup())))
        XCTAssertEqual(GetDeviceCopyStatusHandler(keyValueStore: keyValueStore).handle(GetDeviceCopyStatusQuery()),
                       DeviceCopyStatus(lastCopyDeviceName: nil, lastCopyDate: nil))
    }

    func testNearbyDevicesAreSortedByName() {
        finder.devices = [NearbyDevice(id: "b", name: "Sebastian's iPhone"), NearbyDevice(id: "a", name: "Mac mini")]

        XCTAssertEqual(GetNearbyDevicesHandler(finder: finder).handle(GetNearbyDevicesQuery()).map { $0.name }, ["Mac mini", "Sebastian's iPhone"])
    }

    func testLengthPrefixRoundTrips() {
        let payload = Data(repeating: 7, count: 70_000)

        XCTAssertEqual(DeviceCopyNetwork.readLength(from: DeviceCopyNetwork.makeLengthPrefix(for: payload)), 70_000)
    }
}
