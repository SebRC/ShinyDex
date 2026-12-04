import Foundation

struct SetSaveFileFavouriteCommand {
    let saveFileId: SaveFileID
    let isFavourite: Bool
}

final class SetSaveFileFavouriteHandler {
    private let saveFileRepository: SaveFileRepository

    init(saveFileRepository: SaveFileRepository) {
        self.saveFileRepository = saveFileRepository
    }

    func handle(_ command: SetSaveFileFavouriteCommand) {
        guard var saveFile = saveFileRepository.getAll().first(where: { $0.id == command.saveFileId.rawValue }), saveFile.isFavourite != command.isFavourite else { return }
        saveFile.isFavourite = command.isFavourite
        saveFileRepository.save(saveFile)
    }
}
