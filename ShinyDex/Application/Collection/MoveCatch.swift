import Foundation

struct MoveCatchCommand {
    let catchId: CatchID
    let saveFileId: SaveFileID
}

struct UndoCatchMoveCommand {
    let catchId: CatchID
}

final class MoveCatchHandler {
    private let saveFileRepository: SaveFileRepository
    private let catchPlacementRepository: CatchPlacementRepository
    private let catchRepository: CatchRepository
    private let makeCurrentDate: () -> Date

    init(saveFileRepository: SaveFileRepository, catchPlacementRepository: CatchPlacementRepository, catchRepository: CatchRepository,
         makeCurrentDate: @escaping () -> Date = Date.init) {
        self.saveFileRepository = saveFileRepository
        self.catchPlacementRepository = catchPlacementRepository
        self.catchRepository = catchRepository
        self.makeCurrentDate = makeCurrentDate
    }

    func handle(_ command: MoveCatchCommand) {
        let catchId = command.catchId.rawValue
        let saveFileId = command.saveFileId.rawValue
        guard let caught = catchRepository.get(id: catchId), !caught.isFailed else { return }
        let summaries = SaveFileSummaries(saveFiles: saveFileRepository.getAll(), placements: catchPlacementRepository.getAll(), catches: [caught])
        guard summaries.makeMoveChoices(for: caught).contains(where: { $0.id == command.saveFileId }) else { return }
        catchPlacementRepository.save(CatchPlacement(catchId: catchId, saveFileId: saveFileId, kind: .moved, date: makeCurrentDate()))
    }

    func handle(_ command: UndoCatchMoveCommand) {
        guard let lastMove = findLog().findHistory(of: command.catchId.rawValue).last, lastMove.kind == .moved else { return }
        catchPlacementRepository.delete(id: lastMove.id)
    }

    private func findLog() -> PlacementLog {
        return PlacementLog(placements: catchPlacementRepository.getAll(), saveFileIds: Set(saveFileRepository.getAll().map { $0.id }))
    }
}
