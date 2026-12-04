import Foundation

struct GetCatchWhereaboutsQuery {
    let catchId: CatchID
}

final class GetCatchWhereaboutsHandler {
    private let saveFileRepository: SaveFileRepository
    private let catchPlacementRepository: CatchPlacementRepository
    private let catchRepository: CatchRepository

    init(saveFileRepository: SaveFileRepository, catchPlacementRepository: CatchPlacementRepository, catchRepository: CatchRepository) {
        self.saveFileRepository = saveFileRepository
        self.catchPlacementRepository = catchPlacementRepository
        self.catchRepository = catchRepository
    }

    func handle(_ query: GetCatchWhereaboutsQuery) -> CatchWhereabouts? {
        let catchId = query.catchId.rawValue
        guard let caught = catchRepository.get(id: catchId), !caught.isFailed else { return nil }
        let saveFiles = saveFileRepository.getAll()
        let summaries = SaveFileSummaries(saveFiles: saveFiles, placements: catchPlacementRepository.getAll(), catches: catchRepository.getAll())
        let history = summaries.log.findHistory(of: catchId).compactMap { placement in
            summaries.findSummary(of: placement.saveFileId).map { CatchWhereabouts.Stop(saveFile: $0, isCaught: placement.kind == .caught, date: placement.date) }
        }
        let home = summaries.log.findHome(of: catchId)
        return CatchWhereabouts(origin: summaries.findSummary(of: summaries.log.findOrigin(of: catchId)),
                                home: summaries.findSummary(of: home),
                                history: history,
                                saveFiles: summaries.makeSortedSummaries(of: saveFiles),
                                moveChoices: summaries.makeSortedSummaries(of: saveFiles.filter { $0.id != home }))
    }
}
