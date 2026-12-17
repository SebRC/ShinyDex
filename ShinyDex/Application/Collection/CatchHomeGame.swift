import Foundation

struct CatchHomeGame {
    private let saveFileRepository: SaveFileRepository?
    private let catchPlacementRepository: CatchPlacementRepository?

    init(saveFileRepository: SaveFileRepository? = nil, catchPlacementRepository: CatchPlacementRepository? = nil) {
        self.saveFileRepository = saveFileRepository
        self.catchPlacementRepository = catchPlacementRepository
    }

    func findGame(of caught: Catch) -> Games {
        guard let saveFileRepository = saveFileRepository, let catchPlacementRepository = catchPlacementRepository else { return caught.game }
        let saveFiles = saveFileRepository.getAll()
        let log = PlacementLog(placements: catchPlacementRepository.getAll(), saveFileIds: Set(saveFiles.map { $0.id }))
        guard let homeId = log.findHome(of: caught.id) else { return caught.game }
        return saveFiles.first { $0.id == homeId }?.game ?? caught.game
    }
}
