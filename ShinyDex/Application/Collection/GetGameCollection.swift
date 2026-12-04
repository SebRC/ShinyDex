import Foundation

struct GetGameCollectionQuery {}

final class GetGameCollectionHandler {
    private let saveFileRepository: SaveFileRepository
    private let catchPlacementRepository: CatchPlacementRepository
    private let catchRepository: CatchRepository

    init(saveFileRepository: SaveFileRepository, catchPlacementRepository: CatchPlacementRepository, catchRepository: CatchRepository) {
        self.saveFileRepository = saveFileRepository
        self.catchPlacementRepository = catchPlacementRepository
        self.catchRepository = catchRepository
    }

    func handle(_ query: GetGameCollectionQuery) -> GameCollection {
        let saveFiles = saveFileRepository.getAll()
        let summaries = SaveFileSummaries(saveFiles: saveFiles, placements: catchPlacementRepository.getAll(), catches: catchRepository.getAll())
        let sorted = summaries.makeSortedSummaries(of: saveFiles)
        let byGame = Dictionary(grouping: sorted, by: { $0.game })
        let owned = Games.allCases.compactMap { game in byGame[game].map { GameCollection.OwnedGame(game: game, saveFiles: $0) } }
        return GameCollection(favourites: sorted.filter { $0.isFavourite }, ownedGames: owned)
    }
}
