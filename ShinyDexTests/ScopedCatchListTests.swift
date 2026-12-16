import XCTest
@testable import ShinyDex

final class ScopedCatchListTests: XCTestCase {
    private var store: TestStore!
    private let keyValueStore = InMemoryKeyValueStore()
    private let bulbasaur = 0

    override func setUpWithError() throws {
        store = try TestStore()
        CoreDataPokemonRepository(managedContext: store.context).insert(Pokemon(newlyAddedNamed: "Bulbasaur", number: bulbasaur))
    }

    override func tearDownWithError() throws {
        try store.destroy()
        store = nil
    }

    private func makeContainer() -> AppContainer {
        return AppContainer(coreDataStack: store.stack, resourceLoader: StubResourceLoader(), keyValueStore: keyValueStore, locationLinkProvider: SerebiiLocationLinkProvider(), backupFolder: InMemoryBackupFolder(),
                            saveSyncLinkFolder: InMemorySaveSyncLinkFolder(), appliedRoundEventsRepository: InMemoryAppliedRoundEventsRepository(), linkConnectionStatus: StubLinkConnectionStatus(), nearbyDeviceFinder: StubNearbyDeviceFinder())
    }

    private func logCatch(in game: Games, to container: AppContainer) {
        container.catchRepository.insert(Catch(number: bulbasaur, caughtBall: "poke", game: game, huntMethod: .Encounters, encounters: 100, isShinyCharmActive: false,
                                               caughtDate: Date(timeIntervalSince1970: 1_700_000_000)))
        XCTAssertTrue(container.catchRepository.save())
    }

    func test_collectionAndSpeciesLists_matchTheMenuCount_whenCatchesAreOutOfScope() {
        let container = makeContainer()
        logCatch(in: .Heartgold, to: container)
        logCatch(in: .Scarlet, to: container)
        HuntingScopeReader(keyValueStore: keyValueStore, saveFileRepository: container.saveFileRepository)
            .write(HuntingScope(mode: .upToGeneration(4), isFullOddsOnly: false))

        let collection = container.getCatches.handle(GetCatchesQuery(scope: .collection, includingFailed: false))
        let species = container.getCatches.handle(GetCatchesQuery(scope: .species(bulbasaur), includingFailed: true))

        XCTAssertEqual(container.getMenuSummary.handle(GetMenuSummaryQuery()).caughtCount, 1)
        XCTAssertEqual(collection.map { $0.game }, [.Heartgold])
        XCTAssertEqual(species.map { $0.game }, [.Heartgold])
        XCTAssertEqual(container.catchRepository.getAll().count, 2)
    }
}
