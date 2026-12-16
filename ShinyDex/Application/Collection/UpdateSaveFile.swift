import Foundation

struct UpdateSaveFileCommand {
    let saveFileId: SaveFileID
    let fields: SaveFileFields
}

final class UpdateSaveFileHandler {
    private let saveFileRepository: SaveFileRepository

    init(saveFileRepository: SaveFileRepository) {
        self.saveFileRepository = saveFileRepository
    }

    func handle(_ command: UpdateSaveFileCommand) {
        guard let existing = saveFileRepository.getAll().first(where: { $0.id == command.saveFileId.rawValue }) else { return }
        saveFileRepository.save(SaveFile(id: existing.id, game: existing.game, label: command.fields.label, trainerName: command.fields.trainerName,
                                         trainerId: command.fields.trainerId, language: command.fields.language,
                                         trainerGender: command.fields.trainerGender, journeyIds: existing.journeyIds,
                                         isFavourite: existing.isFavourite, completedMilestones: existing.completedMilestones,
                                         undatedMilestoneIds: existing.undatedMilestoneIds, ground: existing.ground, weather: existing.weather,
                                         timeOfDay: existing.timeOfDay,
                                         createdDate: existing.createdDate))
    }
}
