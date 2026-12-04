import XCTest
@testable import ShinyDex

final class HuntingScopeTests: XCTestCase {
    fileprivate let day = Date(timeIntervalSince1970: 1_700_000_000)

    fileprivate func makeCatch(game: Games, method: HuntMethod = .Encounters, isShinyCharmActive: Bool = false) -> Catch {
        return Catch(number: 1, caughtBall: "poke", game: game, huntMethod: method, encounters: 100, isShinyCharmActive: isShinyCharmActive, caughtDate: day)
    }

    func test_generationPreset_isClampedBetweenGenTwoAndNine() {
        XCTAssertEqual(HuntingScope(mode: .upToGeneration(1), isFullOddsOnly: false).selectedGeneration, 2)
        XCTAssertEqual(HuntingScope(mode: .upToGeneration(12), isFullOddsOnly: false).selectedGeneration, 9)
        XCTAssertNil(HuntingScope.everything.selectedGeneration)
    }

    func test_upToGenFour_includesGenTwoToFourGames_andTheirRegions() {
        let scope = ActiveHuntingScope(scope: HuntingScope(mode: .upToGeneration(4), isFullOddsOnly: false), ownedGames: [])

        XCTAssertTrue(scope.includes(.Gold))
        XCTAssertTrue(scope.includes(.Heartgold))
        XCTAssertFalse(scope.includes(.Red), "Gen 1 has no shinies")
        XCTAssertFalse(scope.includes(.Scarlet))
        XCTAssertEqual(scope.regions, [0, 1, 2, 3])
        XCTAssertTrue(scope.isLimited)
    }

    func test_ownedGames_fallBackToEverything_whenNoneAreOwned() {
        let none = ActiveHuntingScope(scope: HuntingScope(mode: .ownedGames, isFullOddsOnly: false), ownedGames: [])
        let owned = ActiveHuntingScope(scope: HuntingScope(mode: .ownedGames, isFullOddsOnly: false), ownedGames: [.Platinum])

        XCTAssertFalse(none.isLimited)
        XCTAssertEqual(owned.games, [.Platinum])
        XCTAssertEqual(owned.regions, [0, 1, 2, 3])
    }

    func test_fullOdds_onlyCountsEncountersWithoutTheShinyCharm() {
        let scope = ActiveHuntingScope(scope: HuntingScope(mode: .everything, isFullOddsOnly: true), ownedGames: [])

        XCTAssertTrue(scope.counts(makeCatch(game: .Platinum)))
        XCTAssertFalse(scope.counts(makeCatch(game: .Platinum, method: .Pokeradar)))
        XCTAssertFalse(scope.counts(makeCatch(game: .Black2, isShinyCharmActive: true)))
        XCTAssertFalse(scope.allows(.Masuda))
        XCTAssertFalse(scope.allowsShinyCharm)
    }

    func test_reader_roundTripsEveryMode() {
        let reader = HuntingScopeReader(keyValueStore: InMemoryKeyValueStore(), saveFileRepository: InMemorySaveFileRepository())
        XCTAssertEqual(reader.readScope(), .everything)

        for scope in [HuntingScope(mode: .ownedGames, isFullOddsOnly: true), HuntingScope(mode: .upToGeneration(5), isFullOddsOnly: false), .everything] {
            reader.write(scope)
            XCTAssertEqual(reader.readScope(), scope)
        }
    }

    func test_scopedRepository_hidesOutOfScopeCatches_withoutDeletingThem() {
        let catches = InMemoryCatchRepository()
        catches.insert(makeCatch(game: .Platinum))
        catches.insert(makeCatch(game: .Scarlet))
        let reader = HuntingScopeReader(keyValueStore: InMemoryKeyValueStore(), saveFileRepository: InMemorySaveFileRepository())
        let scoped = ScopedCatchRepository(catchRepository: catches, scopeReader: reader)
        XCTAssertEqual(scoped.getAll().count, 2)

        reader.write(HuntingScope(mode: .upToGeneration(4), isFullOddsOnly: false))

        XCTAssertEqual(scoped.getAll().map { $0.game }, [.Platinum])
        XCTAssertEqual(catches.getAll().count, 2)
        let details = GetHuntingScopeHandler(scopeReader: reader, catchRepository: catches).handle(GetHuntingScopeQuery())
        XCTAssertEqual(details.countedCatchCount, 1)
        XCTAssertEqual(details.totalCatchCount, 2)
    }

    func test_gameChoices_onlyOfferOwnedGames_butKeepTheCurrentOne() {
        let saveFiles = InMemorySaveFileRepository()
        saveFiles.save(SaveFile(game: .Platinum, createdDate: day))
        let reader = HuntingScopeReader(keyValueStore: InMemoryKeyValueStore(), saveFileRepository: saveFiles)
        reader.write(HuntingScope(mode: .ownedGames, isFullOddsOnly: false))
        let handler = GetGameChoicesHandler(availability: GameAvailability(), scopeReader: reader)

        XCTAssertEqual(handler.handle(GetGameChoicesQuery(number: nil)).map { $0.game }, [.Platinum])
        XCTAssertEqual(Set(handler.handle(GetGameChoicesQuery(number: nil, keeping: .Scarlet)).map { $0.game }), [.Platinum, .Scarlet])
    }
}
