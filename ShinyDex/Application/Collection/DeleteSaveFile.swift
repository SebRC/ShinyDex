import Foundation

struct DeleteSaveFileCommand {
    let saveFileId: SaveFileID
}

final class DeleteSaveFileHandler {
    private let saveFileRepository: SaveFileRepository
    private let catchPlacementRepository: CatchPlacementRepository

    init(saveFileRepository: SaveFileRepository, catchPlacementRepository: CatchPlacementRepository) {
        self.saveFileRepository = saveFileRepository
        self.catchPlacementRepository = catchPlacementRepository
    }

    func handle(_ command: DeleteSaveFileCommand) {
        let id = command.saveFileId.rawValue
        catchPlacementRepository.getAll().filter { $0.saveFileId == id }.forEach { catchPlacementRepository.delete(id: $0.id) }
        saveFileRepository.delete(id: id)
    }
}
