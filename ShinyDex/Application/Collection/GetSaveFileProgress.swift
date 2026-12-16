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
        return SaveFileProgress(stars: milestones.stars.map { star in
            SaveFileProgress.Item(id: MilestoneID(rawValue: star.id), title: star.title, detail: star.detail,
                                  isCompleted: saveFile.completedMilestoneIds.contains(star.id), completedDate: saveFile.completedMilestones[star.id])
        })
    }
}
