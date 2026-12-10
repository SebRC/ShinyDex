import Foundation

struct RearrangePhotoCommand {
    let photoId: PhotoID
    let playerTile: PhotoTile?
    let placements: [PhotoPlacement]
}

final class RearrangePhotoHandler {
    private let photoRepository: PhotoRepository
    private let catalog: PhotoSpotCatalog

    init(photoRepository: PhotoRepository, catalog: PhotoSpotCatalog) {
        self.photoRepository = photoRepository
        self.catalog = catalog
    }

    func handle(_ command: RearrangePhotoCommand) {
        guard let photo = photoRepository.getAll().first(where: { $0.id == command.photoId.rawValue }),
              let spot = catalog.findSpot(id: photo.spotId) else { return }
        let members = command.placements.map { PhotoMember(catchId: $0.catchId.rawValue, tile: $0.tile) }
        photoRepository.save(Photo(id: photo.id, spotId: photo.spotId, takenDate: photo.takenDate, playerTile: command.playerTile, members: members).placing(on: spot))
    }
}
