import Foundation

struct SetLivesHereGroundCommand {
    let saveFileId: SaveFileID
    let ground: LivesHereGround
}

final class SetLivesHereGroundHandler {
    private let saveFileRepository: SaveFileRepository

    init(saveFileRepository: SaveFileRepository) {
        self.saveFileRepository = saveFileRepository
    }

    func handle(_ command: SetLivesHereGroundCommand) {
        guard var saveFile = saveFileRepository.getAll().first(where: { $0.id == command.saveFileId.rawValue }), saveFile.ground != command.ground else { return }
        saveFile.ground = command.ground
        saveFileRepository.save(saveFile)
    }
}
