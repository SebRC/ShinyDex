import Foundation

struct GetSaveFileProgressQuery {
    let saveFileId: SaveFileID
}

final class GetSaveFileProgressHandler {
    private let saveFileRepository: SaveFileRepository
    private let catalog: MilestoneCatalog

    init(saveFileRepository: SaveFileRepository, catalog: MilestoneCatalog) {
        self.saveFileRepository = saveFileRepository
        self.catalog = catalog
    }

    func handle(_ query: GetSaveFileProgressQuery) -> SaveFileProgress? {
        guard let saveFile = saveFileRepository.getAll().first(where: { $0.id == query.saveFileId.rawValue }) else { return nil }
        let milestones = catalog.findMilestones(for: saveFile.game)
        let makeItem = { (milestone: Milestone) in
            SaveFileProgress.Item(id: MilestoneID(rawValue: milestone.id), title: milestone.title, detail: milestone.detail, imageName: milestone.imageName,
                                  completedDate: saveFile.completedMilestones[milestone.id])
        }
        let sections = MilestoneSection.allCases
            .filter { $0 != .trainerCard }
            .map { SaveFileProgress.Section(kind: $0, items: milestones.findMilestones(in: $0).map(makeItem)) }
            .filter { !$0.items.isEmpty }
        return SaveFileProgress(sections: sections, stars: milestones.stars.map(makeItem))
    }
}
