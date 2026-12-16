import Foundation

struct GetJourneyPlaybackQuery {
    let journeyId: JourneyID
    var includesPhases = true
}

final class GetJourneyPlaybackHandler {
    private let journeyRepository: JourneyRepository
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let saveFileRepository: SaveFileRepository
    private let keyValueStore: KeyValueStore
    private let forms: PokemonForms
    private let calendar: Calendar

    init(journeyRepository: JourneyRepository, catchRepository: CatchRepository, pokemonRepository: PokemonRepository, saveFileRepository: SaveFileRepository,
         keyValueStore: KeyValueStore, forms: PokemonForms = PokemonForms(),
         calendar: Calendar = .current) {
        self.calendar = calendar
        self.journeyRepository = journeyRepository
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.saveFileRepository = saveFileRepository
        self.keyValueStore = keyValueStore
        self.forms = forms
    }

    func handle(_ query: GetJourneyPlaybackQuery) -> JourneyPlayback? {
        guard let journey = journeyRepository.getAll().first(where: { $0.id == query.journeyId.rawValue }) else { return nil }
        let catchesById = Dictionary(catchRepository.getAll().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let companions = journey.findPlaybackCompanions(in: catchesById).filter { query.includesPhases || journey.isTarget($0.id) }
        guard !companions.isEmpty else { return nil }
        let mapper = CatchSummaryMapper(allPokemon: pokemonRepository.getAll(), forms: forms)
        let linkedTrainerGender = saveFileRepository.getAll().first { $0.journeyIds.contains(journey.id) }?.trainerGender
        return JourneyPlayback(journeyName: journey.name,
                               companions: companions.compactMap(mapper.makeSummary),
                               games: Journey.rankPlaybackGames(of: companions),
                               isPlayerFemale: linkedTrainerGender.map { $0 == .girl } ?? keyValueStore.getBool(forKey: JourneyPlaybackKeys.isPlayerFemale),
                               isPlayerFromSaveFile: linkedTrainerGender != nil,
                               luckiestFind: GetJourneyPlaybackHandler.findLuckiest(of: companions),
                               dayNumbers: countDays(of: companions, since: journey.createdDate),
                               startDate: findStart(of: companions, since: journey.createdDate),
                               targetCount: journey.entries.count,
                               caughtTargetCount: journey.countCaught(in: catchesById),
                               phaseCount: companions.filter { !journey.isTarget($0.id) }.count,
                               includesPhases: query.includesPhases)
    }

    private func findStart(of companions: [Catch], since createdDate: Date) -> Date {
        return calendar.startOfDay(for: ([createdDate] + companions.compactMap { $0.caughtDate }).min() ?? createdDate)
    }

    private func countDays(of companions: [Catch], since createdDate: Date) -> [Int?] {
        let start = findStart(of: companions, since: createdDate)
        return companions.map { caught in
            caught.caughtDate.flatMap { calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: $0)).day }.map { $0 + 1 }
        }
    }

    private static func findLuckiest(of companions: [Catch]) -> JourneyPlayback.LuckiestFind? {
        let chances = companions.compactMap { caught in CatchOdds.calculateChanceOfFindingSooner(caught).map { (caught, $0) } }
        guard let luckiest = chances.min(by: { $0.1 < $1.1 }) else { return nil }
        return JourneyPlayback.LuckiestFind(catchId: CatchID(rawValue: luckiest.0.id), chanceOfFindingSooner: luckiest.1)
    }
}
