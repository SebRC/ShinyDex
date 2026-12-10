import XCTest
@testable import ShinyDex

final class SaveSyncLinkTests: XCTestCase {
    private var pokemon: InMemoryPokemonRepository!
    private var hunts: InMemoryHuntRepository!
    private var ledger: InMemoryEncounterLedgerRepository!
    private var dailyEncounters: InMemoryDailyEncountersRepository!
    private var appliedEvents: InMemoryAppliedRoundEventsRepository!
    private var keyValueStore: InMemoryKeyValueStore!
    private var folder: InMemorySaveSyncLinkFolder!
    private var now = Date(timeIntervalSince1970: 1_800_000_000)
    private var huntId: UUID!

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: ["Bulbasaur", "Ivysaur", "Venusaur", "Charmander"])
        hunts = InMemoryHuntRepository()
        ledger = InMemoryEncounterLedgerRepository()
        dailyEncounters = InMemoryDailyEncountersRepository()
        appliedEvents = InMemoryAppliedRoundEventsRepository()
        keyValueStore = InMemoryKeyValueStore()
        folder = InMemorySaveSyncLinkFolder()
        huntId = CreateHuntHandler(huntRepository: hunts, pokemonRepository: pokemon).handle(CreateHuntCommand(name: "Sinnoh", pokemonNumbers: [0, 3])).rawValue
        SetIncrementHandler(pokemonRepository: pokemon).handle(SetIncrementCommand(number: 0, increment: 7))
        SetIncrementHandler(pokemonRepository: pokemon).handle(SetIncrementCommand(number: 3, increment: 3))
    }

    private func makeApplyHuntRounds() -> ApplyHuntRoundsHandler {
        let changeEncounters = ChangeEncountersHandler(pokemonRepository: pokemon, catchRepository: InMemoryCatchRepository(), ledgerRepository: ledger,
                                                       dailyEncountersRepository: dailyEncounters, odds: OddsService(), makeCurrentDate: { [unowned self] in self.now })
        return ApplyHuntRoundsHandler(huntRepository: hunts, appliedRoundEventsRepository: appliedEvents, changeEncounters: changeEncounters,
                                      keyValueStore: keyValueStore, makeCurrentDate: { [unowned self] in self.now })
    }

    private func makeEvent(rounds: Int, huntId: UUID? = nil, id: UUID = UUID()) -> HuntRoundEvent {
        return HuntRoundEvent(id: id, huntId: huntId ?? self.huntId, rounds: rounds, date: now, trigger: "softReset")
    }

    private func getEncounters() -> [Int] {
        return [pokemon.get(number: 0)!.encounters, pokemon.get(number: 3)!.encounters]
    }

    // MARK: Applying rounds

    func test_applyingRounds_addsEachPokemonsIncrementPerRound() {
        let applied = makeApplyHuntRounds().handle(ApplyHuntRoundsCommand(events: [makeEvent(rounds: 1), makeEvent(rounds: 2)]))

        XCTAssertEqual(getEncounters(), [21, 9])
        XCTAssertEqual(applied.newEventCount, 2)
        XCTAssertEqual(ledger.stored?.total, 30)
        XCTAssertEqual(dailyEncounters.getAll().first?.count, 30)
        XCTAssertEqual(keyValueStore.getDate(forKey: SaveSyncLinkKeys.lastRoundDate), now)
    }

    func test_undoingRounds_subtractsTheIncrement_andNeverGoesBelowZero() {
        let handler = makeApplyHuntRounds()
        handler.handle(ApplyHuntRoundsCommand(events: [makeEvent(rounds: 2)]))

        handler.handle(ApplyHuntRoundsCommand(events: [makeEvent(rounds: -1)]))
        XCTAssertEqual(getEncounters(), [7, 3])

        handler.handle(ApplyHuntRoundsCommand(events: [makeEvent(rounds: -5)]))
        XCTAssertEqual(getEncounters(), [0, 0])
        XCTAssertEqual(ledger.stored?.total, 0)
    }

    func test_anEventIsOnlyAppliedOnce_evenWhenItArrivesAgainOrTwiceInOneMessage() {
        let handler = makeApplyHuntRounds()
        let event = makeEvent(rounds: 1)

        let first = handler.handle(ApplyHuntRoundsCommand(events: [event, event]))
        let second = handler.handle(ApplyHuntRoundsCommand(events: [event]))

        XCTAssertEqual(getEncounters(), [7, 3])
        XCTAssertEqual(first.handledIds, [event.id, event.id])
        XCTAssertEqual(first.newEventCount, 1)
        XCTAssertEqual(second.handledIds, [event.id])
        XCTAssertEqual(second.newEventCount, 0)
    }

    func test_anUnknownHunt_isSkippedButStillHandled() {
        let event = makeEvent(rounds: 3, huntId: UUID())

        let applied = makeApplyHuntRounds().handle(ApplyHuntRoundsCommand(events: [event]))

        XCTAssertEqual(getEncounters(), [0, 0])
        XCTAssertEqual(applied.handledIds, [event.id])
        XCTAssertTrue(appliedEvents.stored.contains(event.id))
    }

    func test_crossingAMilestone_isReported() {
        let applied = makeApplyHuntRounds().handle(ApplyHuntRoundsCommand(events: [makeEvent(rounds: 200)]))

        XCTAssertFalse(applied.milestones.isEmpty)
    }

    // MARK: Applied events

    func test_appliedEvents_keepTheLast30Days_orTheLast5000() {
        var events = AppliedRoundEvents()
        let start = Date(timeIntervalSince1970: 0)
        events.record((0..<6000).map { _ in UUID() }, at: start)
        XCTAssertEqual(events.events.count, 6000)

        events.record([UUID()], at: start.addingTimeInterval(AppliedRoundEvents.keptDuration + 1))

        XCTAssertEqual(events.events.count, AppliedRoundEvents.keptCount)
    }

    func test_mostRecentIds_areTheLatestApplied() {
        var events = AppliedRoundEvents()
        let ids = (0..<3).map { _ in UUID() }
        events.record(ids, at: now)

        XCTAssertEqual(events.findMostRecentIds(limit: 2), Array(ids.suffix(2)))
    }

    // MARK: Messages

    private func makeRespond() -> RespondToLinkMessageHandler {
        return RespondToLinkMessageHandler(applyHuntRounds: makeApplyHuntRounds(),
                                           getLinkHunts: GetLinkHuntsHandler(huntRepository: hunts, pokemonRepository: pokemon, appliedRoundEventsRepository: appliedEvents))
    }

    func test_hello_isAnsweredWithHelloThenHunts() {
        let response = makeRespond().handle(RespondToLinkMessageCommand(message: .hello(app: "SaveSync", protocolVersion: 1)))

        XCTAssertEqual(response.replies.first, .hello(app: "ShinyDex", protocolVersion: 1))
        guard case .hunts(let snapshot) = response.replies.last else { return XCTFail("Expected hunts") }
        XCTAssertEqual(snapshot.hunts.map(\.name), ["Sinnoh"])
        XCTAssertEqual(snapshot.hunts.first?.pokemon.map(\.increment), [7, 3])
    }

    func test_rounds_areAcknowledgedThenFollowedByTheNewCounts() {
        let event = makeEvent(rounds: 1)

        let response = makeRespond().handle(RespondToLinkMessageCommand(message: .rounds([event, event])))

        XCTAssertEqual(response.replies.first, .ack([event.id, event.id]))
        guard case .hunts(let snapshot) = response.replies.last else { return XCTFail("Expected hunts") }
        XCTAssertEqual(snapshot.hunts.first?.pokemon.map(\.encounters), [7, 3])
        XCTAssertEqual(snapshot.appliedIds, [event.id])
    }

    func test_messages_decodeDatesWithAndWithoutFractionalSeconds() throws {
        let huntId = UUID()
        let line = """
        {"type":"rounds","events":[{"id":"\(UUID())","huntId":"\(huntId)","rounds":1,"date":"2026-12-07T19:30:00Z","trigger":"softReset"},{"id":"\(UUID())","huntId":"\(huntId)","rounds":-1,"date":"2026-12-07T19:30:00.250Z","trigger":"undo"}]}
        """

        guard case .rounds(let events) = try LinkMessage.decode(line: Data(line.utf8)) else { return XCTFail("Expected rounds") }

        XCTAssertEqual(events.map(\.rounds), [1, -1])
        XCTAssertEqual(events[1].date.timeIntervalSince(events[0].date), 0.25, accuracy: 0.001)
    }

    func test_messages_roundTripAsNewlineTerminatedLines() throws {
        let snapshot = LinkHuntsSnapshot(hunts: [LinkHunt(id: UUID(), name: "Sinnoh", pokemon: [LinkHuntPokemon(number: 413, name: "Mothim", encounters: 4631, increment: 7, shinyOdds: 8192)])],
                                         appliedIds: [UUID()])
        var buffer = LineBuffer()
        let messages: [LinkMessage] = [.hello(app: "ShinyDex", protocolVersion: 1), .hunts(snapshot), .ack([UUID()])]
        let stream = try messages.reduce(Data()) { $0 + (try $1.encodeLine()) }

        let lines = buffer.append(stream.prefix(10)) + buffer.append(stream.dropFirst(10))

        XCTAssertEqual(try lines.map(LinkMessage.decode), messages)
        XCTAssertEqual(stream.last, LineBuffer.newline)
    }

    func test_unknownMessageTypes_areIgnored() throws {
        let message = try LinkMessage.decode(line: Data(#"{"type":"ping"}"#.utf8))

        XCTAssertEqual(message, .unknown("ping"))
        XCTAssertEqual(makeRespond().handle(RespondToLinkMessageCommand(message: message)).replies, [])
    }

    // MARK: Shared folder

    private func addRoundsFile(named fileName: String, _ events: [HuntRoundEvent]) throws {
        try folder.write(try LinkCoding.makeEncoder().encode(LinkRoundsFile(protocol: 1, events: events)), toFileNamed: fileName)
    }

    func test_folderInbox_appliesEveryRoundsFile_andDeletesIt() throws {
        let shared = makeEvent(rounds: 1)
        try addRoundsFile(named: "rounds-1-a.json", [shared])
        try addRoundsFile(named: "rounds-2-b.json", [shared, makeEvent(rounds: 2)])
        try folder.write(Data("{}".utf8), toFileNamed: "hunts.json")

        let applied = ReceiveFolderRoundsHandler(linkFolder: folder, applyHuntRounds: makeApplyHuntRounds()).handle(ReceiveFolderRoundsCommand())

        XCTAssertEqual(getEncounters(), [21, 9])
        XCTAssertEqual(applied.newEventCount, 2)
        XCTAssertEqual(Set(folder.files.keys), ["hunts.json"])
    }

    func test_folderInbox_keepsFilesItCannotReadYet() throws {
        try folder.write(Data("{\"protocol\":1,\"eve".utf8), toFileNamed: "rounds-1-a.json")

        let applied = ReceiveFolderRoundsHandler(linkFolder: folder, applyHuntRounds: makeApplyHuntRounds()).handle(ReceiveFolderRoundsCommand())

        XCTAssertEqual(applied, .none)
        XCTAssertNotNil(folder.files["rounds-1-a.json"])
    }

    func test_folderInbox_doesNothingWithoutABackupFolder() throws {
        folder.isAvailable = false
        try addRoundsFile(named: "rounds-1-a.json", [makeEvent(rounds: 1)])

        ReceiveFolderRoundsHandler(linkFolder: folder, applyHuntRounds: makeApplyHuntRounds()).handle(ReceiveFolderRoundsCommand())

        XCTAssertEqual(getEncounters(), [0, 0])
    }

    func test_publishingHunts_writesTheSnapshotWithoutAType() throws {
        makeApplyHuntRounds().handle(ApplyHuntRoundsCommand(events: [makeEvent(rounds: 1)]))
        let snapshot = GetLinkHuntsHandler(huntRepository: hunts, pokemonRepository: pokemon, appliedRoundEventsRepository: appliedEvents).handle(GetLinkHuntsQuery())

        XCTAssertTrue(PublishLinkHuntsHandler(linkFolder: folder).handle(PublishLinkHuntsCommand(snapshot: snapshot)))

        let data = try XCTUnwrap(folder.files["hunts.json"])
        XCTAssertEqual(try LinkCoding.makeDecoder().decode(LinkHuntsSnapshot.self, from: data), snapshot)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["hunts", "appliedIds"])
    }

    func testRoundsAppliedNotificationCarriesMilestones() {
        let milestone = ReachedMilestone(number: 0, pokemonName: "Bulbasaur", kind: .encounters(100))
        let notification = Notification(name: .saveSyncRoundsApplied, object: nil,
                                        userInfo: [Notification.reachedMilestonesKey: [milestone]])
        XCTAssertEqual(notification.reachedMilestones, [milestone])
        XCTAssertEqual(Notification(name: .saveSyncRoundsApplied).reachedMilestones, [])
    }
}
