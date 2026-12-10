import Foundation

struct DeletePhotoCommand {
    let photoId: PhotoID
}

final class DeletePhotoHandler {
    private let photoRepository: PhotoRepository

    init(photoRepository: PhotoRepository) {
        self.photoRepository = photoRepository
    }

    func handle(_ command: DeletePhotoCommand) {
        photoRepository.delete(id: command.photoId.rawValue)
    }
}
