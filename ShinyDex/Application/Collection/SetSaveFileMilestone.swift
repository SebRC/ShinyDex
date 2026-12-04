import Foundation

struct SetSaveFileMilestoneCommand {
    let saveFileId: SaveFileID
    let milestoneId: MilestoneID
    let isCompleted: Bool
}

final class SetSaveFileMilestoneHandler {
    private let saveFileRepository: SaveFileRepository
    private let catalog: MilestoneCatalog
    private let makeCurrentDate: () -> Date

    init(saveFileRepository: SaveFileRepository, catalog: MilestoneCatalog, makeCurrentDate: @escaping () -> Date = Date.init) {
        self.saveFileRepository = saveFileRepository
        self.catalog = catalog
        self.makeCurrentDate = makeCurrentDate
    }

    func handle(_ command: SetSaveFileMilestoneCommand) {
        guard var saveFile = saveFileRepository.getAll().first(where: { $0.id == command.saveFileId.rawValue }),
              catalog.findMilestones(for: saveFile.game).findMilestone(command.milestoneId.rawValue) != nil,
              saveFile.completedMilestoneIds.contains(command.milestoneId.rawValue) != command.isCompleted else { return }
        saveFile.setMilestone(command.milestoneId.rawValue, isCompleted: command.isCompleted, on: makeCurrentDate())
        saveFileRepository.save(saveFile)
    }
}
