import Foundation

struct GetPhotoCandidatesQuery {
    let game: PhotoGame
}

final class GetPhotoCandidatesHandler {
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let forms: PokemonForms
    private let genders: PokemonGenders

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository, forms: PokemonForms, genders: PokemonGenders) {
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.forms = forms
        self.genders = genders
    }

    func handle(_ query: GetPhotoCandidatesQuery) -> PhotoCandidates {
        let mapper = CatchSummaryMapper(allPokemon: pokemonRepository.getAll(), forms: forms, genders: genders)
        let candidates = catchRepository.getAll()
            .filter { !$0.isFailed && Photo.canPhotograph(number: $0.number) }
            .sorted { ($0.caughtDate ?? .distantPast) > ($1.caughtDate ?? .distantPast) }
            .compactMap(mapper.makeSummary)
        let games = query.game.games
        return PhotoCandidates(game: query.game, caughtInGame: candidates.filter { games.contains($0.game) },
                               caughtElsewhere: candidates.filter { !games.contains($0.game) })
    }
}
