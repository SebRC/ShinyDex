import Foundation

struct SetCatchOriginCommand {
    let catchId: CatchID
    let saveFileId: SaveFileID?
}

final class SetCatchOriginHandler {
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

    func handle(_ command: SetCatchOriginCommand) {
        let catchId = command.catchId.rawValue
        guard let caught = catchRepository.get(id: catchId), !caught.isFailed else { return }
        let existing = catchPlacementRepository.getAll().filter { $0.catchId == catchId && $0.kind == .caught }
        existing.forEach { catchPlacementRepository.delete(id: $0.id) }
        guard let saveFileId = command.saveFileId?.rawValue,
              let saveFile = saveFileRepository.getAll().first(where: { $0.id == saveFileId }), saveFile.game == caught.game else { return }
        catchPlacementRepository.save(CatchPlacement(catchId: catchId, saveFileId: saveFileId, kind: .caught, date: caught.caughtDate ?? makeCurrentDate()))
    }
}
