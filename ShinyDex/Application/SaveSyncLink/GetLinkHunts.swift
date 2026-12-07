import Foundation

struct GetLinkHuntsQuery {}

final class GetLinkHuntsHandler {
    private let huntRepository: HuntRepository
    private let pokemonRepository: PokemonRepository
    private let appliedRoundEventsRepository: AppliedRoundEventsRepository

    init(huntRepository: HuntRepository, pokemonRepository: PokemonRepository, appliedRoundEventsRepository: AppliedRoundEventsRepository) {
        self.huntRepository = huntRepository
        self.pokemonRepository = pokemonRepository
        self.appliedRoundEventsRepository = appliedRoundEventsRepository
    }

    func handle(_ query: GetLinkHuntsQuery) -> LinkHuntsSnapshot {
        let allPokemon = pokemonRepository.getAll()
        let hunts = huntRepository.getAll()
            .sorted { $0.priority < $1.priority }
            .map { hunt in
                LinkHunt(id: hunt.id, name: hunt.name, pokemon: hunt.indexes
                    .compactMap { allPokemon[safe: $0] }
                    .sorted { $0.number < $1.number }
                    .map { LinkHuntPokemon(number: $0.number, name: $0.name, encounters: $0.encounters, increment: $0.increment, shinyOdds: $0.shinyOdds) })
            }
        let appliedIds = appliedRoundEventsRepository.get().findMostRecentIds(limit: SaveSyncLink.reportedAppliedIdCount)
        return LinkHuntsSnapshot(hunts: hunts, appliedIds: appliedIds)
    }
}
