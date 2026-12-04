import Foundation

struct GetJourneySaveFileQuery {
    let journeyId: JourneyID
}

struct LinkJourneyToSaveFileCommand {
    let journeyId: JourneyID
    let saveFileId: SaveFileID?
}

final class GetJourneySaveFileHandler {
    private let saveFileRepository: SaveFileRepository
    private let catchPlacementRepository: CatchPlacementRepository
    private let catchRepository: CatchRepository

    init(saveFileRepository: SaveFileRepository, catchPlacementRepository: CatchPlacementRepository, catchRepository: CatchRepository) {
        self.saveFileRepository = saveFileRepository
        self.catchPlacementRepository = catchPlacementRepository
        self.catchRepository = catchRepository
    }

    func handle(_ query: GetJourneySaveFileQuery) -> JourneySaveFile {
        let saveFiles = saveFileRepository.getAll()
        let summaries = SaveFileSummaries(saveFiles: saveFiles, placements: catchPlacementRepository.getAll(), catches: catchRepository.getAll())
        let linked = saveFiles.first { $0.journeyIds.contains(query.journeyId.rawValue) }
        return JourneySaveFile(linked: linked.map(summaries.makeSummary), choices: summaries.makeSortedSummaries(of: saveFiles))
    }
}

final class LinkJourneyToSaveFileHandler {
    private let saveFileRepository: SaveFileRepository

    init(saveFileRepository: SaveFileRepository) {
        self.saveFileRepository = saveFileRepository
    }

    func handle(_ command: LinkJourneyToSaveFileCommand) {
        let journeyId = command.journeyId.rawValue
        for var saveFile in saveFileRepository.getAll() {
            let shouldLink = saveFile.id == command.saveFileId?.rawValue
            guard saveFile.journeyIds.contains(journeyId) != shouldLink else { continue }
            saveFile.journeyIds = shouldLink ? saveFile.journeyIds + [journeyId] : saveFile.journeyIds.filter { $0 != journeyId }
            saveFileRepository.save(saveFile)
        }
    }
}
