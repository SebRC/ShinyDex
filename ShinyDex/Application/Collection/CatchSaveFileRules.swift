import Foundation

final class CatchSaveFileRules {
    private let saveFileRepository: SaveFileRepository
    private let catchPlacementRepository: CatchPlacementRepository

    init(saveFileRepository: SaveFileRepository, catchPlacementRepository: CatchPlacementRepository) {
        self.saveFileRepository = saveFileRepository
        self.catchPlacementRepository = catchPlacementRepository
    }

    func placeNewCatch(_ caught: Catch, on date: Date) {
        guard !caught.isFailed else { return }
        let candidates = saveFileRepository.getAll().filter { $0.game == caught.game }
        guard candidates.count == 1, let onlyFile = candidates.first else { return }
        catchPlacementRepository.save(CatchPlacement(catchId: caught.id, saveFileId: onlyFile.id, kind: .caught, date: caught.caughtDate ?? date))
    }

    func forgetMismatchedOrigin(of caught: Catch) {
        let gamesById = Dictionary(uniqueKeysWithValues: saveFileRepository.getAll().map { ($0.id, $0.game) })
        catchPlacementRepository.getAll()
            .filter { $0.catchId == caught.id && $0.kind == .caught && gamesById[$0.saveFileId] != caught.game }
            .forEach { catchPlacementRepository.delete(id: $0.id) }
    }
}
