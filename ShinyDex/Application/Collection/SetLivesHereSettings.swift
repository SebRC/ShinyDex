import Foundation

struct SetLivesHereTimeOfDayCommand {
    let saveFileId: SaveFileID
    let timeOfDay: LivesHereTimeOfDay
}

final class SetLivesHereTimeOfDayHandler {
    private let saveFileRepository: SaveFileRepository

    init(saveFileRepository: SaveFileRepository) {
        self.saveFileRepository = saveFileRepository
    }

    func handle(_ command: SetLivesHereTimeOfDayCommand) {
        guard var saveFile = saveFileRepository.getAll().first(where: { $0.id == command.saveFileId.rawValue }), saveFile.timeOfDay != command.timeOfDay else { return }
        saveFile.timeOfDay = command.timeOfDay
        saveFileRepository.save(saveFile)
    }
}
