import Foundation

struct TakePhotoCommand {
    let spotId: Int
    let playerTile: PhotoTile?
    let placements: [PhotoPlacement]
}

final class TakePhotoHandler {
    private let photoRepository: PhotoRepository
    private let catalog: PhotoSpotCatalog
    private let makeCurrentDate: () -> Date

    init(photoRepository: PhotoRepository, catalog: PhotoSpotCatalog, makeCurrentDate: @escaping () -> Date = Date.init) {
        self.photoRepository = photoRepository
        self.catalog = catalog
        self.makeCurrentDate = makeCurrentDate
    }

    @discardableResult
    func handle(_ command: TakePhotoCommand) -> PhotoID? {
        guard let spot = catalog.findSpot(id: command.spotId) else { return nil }
        let members = command.placements.map { PhotoMember(catchId: $0.catchId.rawValue, tile: $0.tile) }
        let photo = Photo(spotId: spot.id, takenDate: makeCurrentDate(), playerTile: command.playerTile, members: members).placing(on: spot)
        photoRepository.save(photo)
        return PhotoID(rawValue: photo.id)
    }
}
