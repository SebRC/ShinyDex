import XCTest
@testable import ShinyDex

final class PhotoTests: XCTestCase {
    private func tile(_ column: Int, _ row: Int) -> PhotoTile {
        return PhotoTile(column: column, row: row)
    }

    private func makeSpot(tiles: [(Int, Int, Int?)]) -> PhotoSpot {
        return PhotoSpot(id: 7, name: "Route 32", region: "Johto", game: .heartGoldSoulSilver, imageName: "photo-spot-7",
                         tiles: tiles.map { PhotoSpotTile(tile: tile($0.0, $0.1), x: 0.5, y: 0.5, scale: 0.01, defaultSlot: $0.2) })
    }

    func test_members_keepOnePokemonPerTile_offThePlayersTile_andAtMostSix() {
        let first = UUID()
        let members = [PhotoMember(catchId: first, tile: tile(0, 0)), PhotoMember(catchId: first, tile: tile(1, 0)), PhotoMember(catchId: UUID(), tile: tile(1, 0))]
            + (2...8).map { PhotoMember(catchId: UUID(), tile: tile($0, 0)) }

        let photo = Photo(spotId: 7, takenDate: Date(), playerTile: tile(0, 0), members: members)

        XCTAssertEqual(photo.members.count, Photo.maximumMembers)
        XCTAssertEqual(photo.members.first, PhotoMember(catchId: first, tile: tile(1, 0)))
        XCTAssertEqual(Set(photo.members.map { $0.tile }).count, photo.members.count)
    }

    func test_placingOnASpot_dropsEveryoneStandingOutsideIt() {
        let spot = makeSpot(tiles: [(0, 0, nil), (1, -1, 1)])
        let photo = Photo(spotId: 7, takenDate: Date(), playerTile: tile(9, 9),
                          members: [PhotoMember(catchId: UUID(), tile: tile(1, -1)), PhotoMember(catchId: UUID(), tile: tile(5, 5))])

        let placed = photo.placing(on: spot)

        XCTAssertNil(placed.playerTile)
        XCTAssertEqual(placed.members.map { $0.tile }, [tile(1, -1)])
    }

    func test_freeTiles_followTheGameSlotsFirst_thenTheTilesNearestThePlayer() {
        let spot = makeSpot(tiles: [(0, 0, nil), (3, -3, nil), (-1, 0, nil), (1, -1, 1), (2, 0, 0)])

        XCTAssertEqual(spot.findFreeTiles(count: 3, avoiding: [tile(0, 0)]), [tile(2, 0), tile(1, -1), tile(-1, 0)])
        XCTAssertEqual(spot.findFreeTiles(count: 9, avoiding: []).count, 5)
        XCTAssertEqual(spot.findDefaultPlayerTile(), tile(0, 0))
    }

    func test_onlyPokemonFromTheFirstFourGenerationsCanBePhotographed() {
        XCTAssertTrue(Photo.canPhotograph(number: 0))
        XCTAssertTrue(Photo.canPhotograph(number: 492))
        XCTAssertFalse(Photo.canPhotograph(number: 493))
    }

    func test_bundledSpots_eachHaveRoomForThePlayerAndAFullParty() {
        let catalog = PhotoSpotsLoader.load(from: BundleResourceLoader(bundle: Bundle(for: AppContainer.self)))

        XCTAssertTrue(catalog.spots.contains { $0.game == .heartGoldSoulSilver })
        XCTAssertTrue(catalog.spots.contains { $0.game == .platinum && $0.region == "Sinnoh" })
        for spot in catalog.spots {
            XCTAssertNotNil(UIImage(named: spot.imageName, in: Bundle(for: AppContainer.self), with: nil), spot.name)
            XCTAssertGreaterThan(spot.tiles.count, Photo.maximumMembers, spot.name)
        }
    }
}

final class PhotoHandlerTests: XCTestCase {
    private let spotId = 0
    private var photos: InMemoryPhotoRepository!
    private var catches: InMemoryCatchRepository!
    private var pokemon: InMemoryPokemonRepository!
    private var catalog: PhotoSpotCatalog!

    override func setUp() {
        photos = InMemoryPhotoRepository()
        catches = InMemoryCatchRepository()
        pokemon = InMemoryPokemonRepository(names: (0..<500).map { "Pokemon \($0)" })
        catalog = PhotoSpotCatalog(spots: [PhotoSpot(id: spotId, name: "New Bark Town", region: "Johto", game: .heartGoldSoulSilver, imageName: "photo-spot-0", tiles: [
            PhotoSpotTile(tile: PhotoTile(column: 0, row: 0), x: 0.3, y: 0.8, scale: 0.015, defaultSlot: nil),
            PhotoSpotTile(tile: PhotoTile(column: 2, row: 0), x: 0.6, y: 0.8, scale: 0.015, defaultSlot: 0),
            PhotoSpotTile(tile: PhotoTile(column: 1, row: -1), x: 0.5, y: 0.7, scale: 0.014, defaultSlot: 1)
        ])])
    }

    @discardableResult
    private func addCatch(number: Int, game: Games, day: Int, isFailed: Bool = false) -> Catch {
        let caught = Catch(number: number, caughtBall: "poke", game: game, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false,
                           caughtDate: Date(timeIntervalSince1970: TimeInterval(day) * 86_400), isFailed: isFailed)
        catches.insert(caught)
        return caught
    }

    private func getPhotos() -> [PhotoSummary] {
        return GetPhotosHandler(photoRepository: photos, catchRepository: catches, pokemonRepository: pokemon, catalog: catalog, forms: PokemonForms(),
                                genders: PokemonGenders(), keyValueStore: InMemoryKeyValueStore()).handle(GetPhotosQuery()).photos
    }

    func test_candidates_putHeartGoldAndSoulSilverCatchesFirst_newestFirst_leavingOutFailsAndNewerGenerations() {
        let older = addCatch(number: 151, game: .SoulSilver, day: 1)
        let newer = addCatch(number: 24, game: .Heartgold, day: 5)
        let elsewhere = addCatch(number: 3, game: .Scarlet, day: 3)
        addCatch(number: 600, game: .Heartgold, day: 4)
        addCatch(number: 10, game: .Heartgold, day: 6, isFailed: true)

        let candidates = GetPhotoCandidatesHandler(catchRepository: catches, pokemonRepository: pokemon, forms: PokemonForms(), genders: PokemonGenders())
            .handle(GetPhotoCandidatesQuery(game: .heartGoldSoulSilver))

        XCTAssertEqual(candidates.caughtInGame.map { $0.id.rawValue }, [newer.id, older.id])
        XCTAssertEqual(candidates.caughtElsewhere.map { $0.id.rawValue }, [elsewhere.id])
    }

    func test_candidatesForAPlatinumSpot_putSinnohGameCatchesFirst() {
        let heartGold = addCatch(number: 24, game: .Heartgold, day: 1)
        let pearl = addCatch(number: 151, game: .Pearl, day: 2)
        let platinum = addCatch(number: 3, game: .Platinum, day: 3)

        let candidates = GetPhotoCandidatesHandler(catchRepository: catches, pokemonRepository: pokemon, forms: PokemonForms(), genders: PokemonGenders())
            .handle(GetPhotoCandidatesQuery(game: .platinum))

        XCTAssertEqual(candidates.caughtInGame.map { $0.id.rawValue }, [platinum.id, pearl.id])
        XCTAssertEqual(candidates.caughtElsewhere.map { $0.id.rawValue }, [heartGold.id])
    }

    func test_takingAPhoto_keepsOnlyPlacementsOnTheSpot() {
        let caught = addCatch(number: 24, game: .Heartgold, day: 1)
        let taken = Date(timeIntervalSince1970: 1_000)

        let id = TakePhotoHandler(photoRepository: photos, catalog: catalog, makeCurrentDate: { taken })
            .handle(TakePhotoCommand(spotId: spotId, playerTile: PhotoTile(column: 0, row: 0),
                                     placements: [PhotoPlacement(catchId: CatchID(rawValue: caught.id), tile: PhotoTile(column: 1, row: -1)),
                                                  PhotoPlacement(catchId: CatchID(rawValue: UUID()), tile: PhotoTile(column: 8, row: 8))]))

        let photo = getPhotos().first
        XCTAssertEqual(photo?.id, id)
        XCTAssertEqual(photo?.takenDate, taken)
        XCTAssertEqual(photo?.playerTile, PhotoTile(column: 0, row: 0))
        XCTAssertEqual(photo?.members.map { $0.pokemon.id.rawValue }, [caught.id])
        XCTAssertEqual(photos.stored.first?.members.count, 1)
    }

    func test_takingAPhotoAtAnUnknownSpot_savesNothing() {
        let id = TakePhotoHandler(photoRepository: photos, catalog: catalog).handle(TakePhotoCommand(spotId: 99, playerTile: nil, placements: []))

        XCTAssertNil(id)
        XCTAssertTrue(photos.stored.isEmpty)
    }

    func test_rearrangingAPhoto_movesEveryone_andKeepsTheDateItWasTaken() {
        let caught = addCatch(number: 24, game: .Heartgold, day: 1)
        let original = Photo(spotId: spotId, takenDate: Date(timeIntervalSince1970: 50), playerTile: PhotoTile(column: 0, row: 0),
                             members: [PhotoMember(catchId: caught.id, tile: PhotoTile(column: 2, row: 0))])
        photos.save(original)

        RearrangePhotoHandler(photoRepository: photos, catalog: catalog)
            .handle(RearrangePhotoCommand(photoId: PhotoID(rawValue: original.id), playerTile: nil,
                                          placements: [PhotoPlacement(catchId: CatchID(rawValue: caught.id), tile: PhotoTile(column: 0, row: 0))]))

        XCTAssertEqual(photos.stored, [Photo(id: original.id, spotId: spotId, takenDate: original.takenDate, playerTile: nil,
                                             members: [PhotoMember(catchId: caught.id, tile: PhotoTile(column: 0, row: 0))])])
    }

    func test_photos_listNewestFirst_leavingOutReleasedPokemonAndUnknownSpots() {
        let caught = addCatch(number: 24, game: .Heartgold, day: 1)
        let older = Photo(spotId: spotId, takenDate: Date(timeIntervalSince1970: 10), playerTile: nil,
                          members: [PhotoMember(catchId: caught.id, tile: PhotoTile(column: 2, row: 0)), PhotoMember(catchId: UUID(), tile: PhotoTile(column: 1, row: -1))])
        let newer = Photo(spotId: spotId, takenDate: Date(timeIntervalSince1970: 20), playerTile: PhotoTile(column: 0, row: 0), members: [])
        photos.save(older)
        photos.save(newer)
        photos.save(Photo(spotId: 99, takenDate: Date(timeIntervalSince1970: 30), playerTile: nil, members: []))

        let summaries = getPhotos()

        XCTAssertEqual(summaries.map { $0.id.rawValue }, [newer.id, older.id])
        XCTAssertEqual(summaries.last?.members.map { $0.pokemon.id.rawValue }, [caught.id])
    }

    func test_deletingAPhoto_removesIt() {
        let photo = Photo(spotId: spotId, takenDate: Date(), playerTile: nil, members: [])
        photos.save(photo)

        DeletePhotoHandler(photoRepository: photos).handle(DeletePhotoCommand(photoId: PhotoID(rawValue: photo.id)))

        XCTAssertTrue(photos.stored.isEmpty)
    }
}
