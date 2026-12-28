import Foundation

struct GetCatchRateGamesQuery {
    let number: Int?
    var currentGame: Games? = nil
    var huntGame: Games? = nil
}

struct CatchRateGames: Equatable {
    let pokemonName: String?
    let choices: [GameChoice]
    let selectedGame: Games?
}

final class GetCatchRateGamesHandler {
    private static let preferredAvailabilities: [GameChoice.Availability] = [.catchable, .shinyLocked, .tradeOnly]

    private let pokemonRepository: PokemonRepository
    private let getGameChoices: GetGameChoicesHandler

    init(pokemonRepository: PokemonRepository, getGameChoices: GetGameChoicesHandler) {
        self.pokemonRepository = pokemonRepository
        self.getGameChoices = getGameChoices
    }

    func handle(_ query: GetCatchRateGamesQuery) -> CatchRateGames {
        let choices = getGameChoices.handle(GetGameChoicesQuery(number: query.number, keeping: query.huntGame))
            .filter { CatchRateCalculator.isSupported($0.game) }
        let currentGame = query.currentGame.flatMap { current in choices.first { $0.game == current }?.game }
        return CatchRateGames(pokemonName: query.number.flatMap { pokemonRepository.get(number: $0)?.name },
                              choices: choices,
                              selectedGame: currentGame ?? GetCatchRateGamesHandler.findDefaultGame(in: choices))
    }

    private static func findDefaultGame(in choices: [GameChoice]) -> Games? {
        let candidates = preferredAvailabilities.lazy.map { availability in choices.filter { $0.availability == availability }.map { $0.game } }.first { !$0.isEmpty } ?? []
        let newestGeneration = candidates.map(BallRules.findGeneration).max()
        return candidates.first { BallRules.findGeneration(of: $0) == newestGeneration }
    }
}
