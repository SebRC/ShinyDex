import Foundation

struct PhotoSpotSummary: Equatable {
    let id: Int
    let name: String
    let region: String
    let game: PhotoGame
    let imageName: String
    let tiles: [PhotoSpotTile]
    let defaultPlayerTile: PhotoTile?
    private let spot: PhotoSpot

    init(of spot: PhotoSpot) {
        self.spot = spot
        id = spot.id
        name = spot.name
        region = spot.region
        game = spot.game
        imageName = spot.imageName
        tiles = spot.tiles
        defaultPlayerTile = spot.findDefaultPlayerTile()
    }

    func findFreeTiles(count: Int, avoiding taken: Set<PhotoTile>) -> [PhotoTile] {
        return spot.findFreeTiles(count: count, avoiding: taken)
    }
}

struct PhotoMemberSummary: Equatable {
    let pokemon: CatchSummary
    let tile: PhotoTile
}

struct PhotoSummary: Equatable {
    let id: PhotoID
    let spot: PhotoSpotSummary
    let takenDate: Date
    let playerTile: PhotoTile?
    let members: [PhotoMemberSummary]
}

struct PhotoAlbum: Equatable {
    let photos: [PhotoSummary]
    let isPlayerFemale: Bool
}

struct PhotoPlacement: Equatable {
    let catchId: CatchID
    let tile: PhotoTile
}

struct PhotoCandidates: Equatable {
    let game: PhotoGame
    let caughtInGame: [CatchSummary]
    let caughtElsewhere: [CatchSummary]

    var all: [CatchSummary] {
        return caughtInGame + caughtElsewhere
    }

    var isEmpty: Bool {
        return all.isEmpty
    }
}

struct PhotoSummaryMapper {
    private let catalog: PhotoSpotCatalog
    private let catchesById: [UUID: Catch]
    private let mapper: CatchSummaryMapper

    init(catalog: PhotoSpotCatalog, catches: [Catch], mapper: CatchSummaryMapper) {
        self.catalog = catalog
        catchesById = Dictionary(catches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.mapper = mapper
    }

    func makeSummary(of photo: Photo) -> PhotoSummary? {
        guard let spot = catalog.findSpot(id: photo.spotId) else { return nil }
        let placed = photo.placing(on: spot)
        let members = placed.members.compactMap { member in
            catchesById[member.catchId].flatMap(mapper.makeSummary).map { PhotoMemberSummary(pokemon: $0, tile: member.tile) }
        }
        return PhotoSummary(id: PhotoID(rawValue: photo.id), spot: PhotoSpotSummary(of: spot), takenDate: photo.takenDate, playerTile: placed.playerTile, members: members)
    }
}
