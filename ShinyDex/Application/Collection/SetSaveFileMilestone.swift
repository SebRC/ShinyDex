import Foundation

struct SetSaveFileMilestoneCommand {
    let saveFileId: SaveFileID
    let milestoneId: MilestoneID
    let isCompleted: Bool
    let completedDate: Date?
}

final class SetSaveFileMilestoneHandler {
    private let saveFileRepository: SaveFileRepository
    private let catalog: MilestoneCatalog

    init(saveFileRepository: SaveFileRepository, catalog: MilestoneCatalog) {
        self.saveFileRepository = saveFileRepository
        self.catalog = catalog
    }

    func handle(_ command: SetSaveFileMilestoneCommand) {
        guard var saveFile = saveFileRepository.getAll().first(where: { $0.id == command.saveFileId.rawValue }),
              catalog.findMilestones(for: saveFile.game).findMilestone(command.milestoneId.rawValue) != nil else { return }
        if command.isCompleted {
            saveFile.completeMilestone(command.milestoneId.rawValue, on: command.completedDate)
        }
        else {
            saveFile.removeMilestone(command.milestoneId.rawValue)
        }
        saveFileRepository.save(saveFile)
    }
}
