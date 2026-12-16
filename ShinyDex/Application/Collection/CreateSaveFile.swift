import Foundation

struct SaveFileFields: Equatable {
    var label: String?
    var trainerName: String?
    var trainerId: Int?
    var language: GameLanguage?
    var trainerGender: TrainerGender?
}

struct CreateSaveFileCommand {
    let game: Games
    let fields: SaveFileFields
}

final class CreateSaveFileHandler {
    private let saveFileRepository: SaveFileRepository
    private let makeCurrentDate: () -> Date

    init(saveFileRepository: SaveFileRepository, makeCurrentDate: @escaping () -> Date = Date.init) {
        self.saveFileRepository = saveFileRepository
        self.makeCurrentDate = makeCurrentDate
    }

    @discardableResult
    func handle(_ command: CreateSaveFileCommand) -> SaveFileID {
        let saveFile = SaveFile(game: command.game, label: command.fields.label, trainerName: command.fields.trainerName, trainerId: command.fields.trainerId,
                                language: command.fields.language, trainerGender: command.fields.trainerGender, createdDate: makeCurrentDate())
        saveFileRepository.save(saveFile)
        return SaveFileID(rawValue: saveFile.id)
    }
}
