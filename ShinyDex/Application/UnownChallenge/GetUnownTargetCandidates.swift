import Foundation

struct GetUnownTargetCandidatesQuery {
    let letter: UnownLetter
}

final class GetUnownTargetCandidatesHandler {
    private let pokemonRepository: PokemonRepository
    private let catchRepository: CatchRepository
    private let availability: GameAvailability
    private let scopeReader: HuntingScopeReader

    init(pokemonRepository: PokemonRepository, catchRepository: CatchRepository, availability: GameAvailability, scopeReader: HuntingScopeReader) {
        self.pokemonRepository = pokemonRepository
        self.catchRepository = catchRepository
        self.availability = availability
        self.scopeReader = scopeReader
    }

    func handle(_ query: GetUnownTargetCandidatesQuery) -> [UnownTargetCandidate] {
        let scope = scopeReader.readActiveScope()
        let gamesWithShinies = Games.allCases.filter(GetUnownTargetCandidatesHandler.canBeShiny)
        let gamesInScope = Set(gamesWithShinies.filter(scope.includes))
        let catchCounts = CatchRules.countByNumber(catchRepository.getAll().filter { !$0.isFailed })
        return pokemonRepository.getAll().filter { query.letter.matches($0.name) }.compactMap { pokemon in
            let huntableGames = gamesWithShinies.filter { availability.findAvailability(of: pokemon.number, in: $0) == .catchable }
            guard !huntableGames.isEmpty else { return nil }
            return UnownTargetCandidate(number: pokemon.number, name: pokemon.name, catchCount: catchCounts[pokemon.number] ?? 0,
                                        isInScope: huntableGames.contains(where: gamesInScope.contains))
        }
    }

    private static func canBeShiny(in game: Games) -> Bool {
        return (GamesList.games[game]?.generation ?? 0) >= HuntingScope.lowestGeneration
    }
}
