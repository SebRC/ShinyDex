import Foundation

struct GetSaveFileDetailsQuery {
    let saveFileId: SaveFileID
}

final class GetSaveFileDetailsHandler {
    private let saveFileRepository: SaveFileRepository
    private let catchPlacementRepository: CatchPlacementRepository
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let journeyRepository: JourneyRepository
    private let forms: PokemonForms

    init(saveFileRepository: SaveFileRepository, catchPlacementRepository: CatchPlacementRepository, catchRepository: CatchRepository,
         pokemonRepository: PokemonRepository, journeyRepository: JourneyRepository, forms: PokemonForms = PokemonForms()) {
        self.saveFileRepository = saveFileRepository
        self.catchPlacementRepository = catchPlacementRepository
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.journeyRepository = journeyRepository
        self.forms = forms
    }

    func handle(_ query: GetSaveFileDetailsQuery) -> SaveFileDetails? {
        let saveFiles = saveFileRepository.getAll()
        guard let saveFile = saveFiles.first(where: { $0.id == query.saveFileId.rawValue }) else { return nil }
        let catches = catchRepository.getAll()
        let summaries = SaveFileSummaries(saveFiles: saveFiles, placements: catchPlacementRepository.getAll(), catches: catches)
        let mapper = CatchSummaryMapper(allPokemon: pokemonRepository.getAll(), forms: forms)
        let makeCatchSummaries = { (ids: Set<UUID>) -> [CatchSummary] in
            CatchRules.sortedByKnownDateFirst(catches.filter { ids.contains($0.id) }).compactMap(mapper.makeSummary)
        }
        let journeyIds = Set(saveFile.journeyIds)
        let journeys = journeyRepository.getAll().filter { journeyIds.contains($0.id) }
            .map { SaveFileDetails.LinkedJourney(id: JourneyID(rawValue: $0.id), name: $0.name) }
        return SaveFileDetails(summary: summaries.makeSummary(of: saveFile),
                               living: makeCatchSummaries(summaries.log.findCatchIds(livingIn: saveFile.id)),
                               caughtHere: makeCatchSummaries(summaries.log.findCatchIds(caughtOn: saveFile.id)),
                               journeys: journeys)
    }
}
