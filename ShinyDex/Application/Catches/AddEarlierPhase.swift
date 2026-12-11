import Foundation

struct AddEarlierPhaseCommand {
    let huntedNumber: Int
    let catchId: CatchID
}

final class AddEarlierPhaseHandler {
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository) {
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
    }

    func handle(_ command: AddEarlierPhaseCommand) {
        guard let hunted = pokemonRepository.get(number: command.huntedNumber), hunted.isBeingHunted,
              let phase = catchRepository.get(id: command.catchId.rawValue),
              PhaseLinks(catches: catchRepository.getAll(), pokemon: pokemonRepository.getAll()).canLinkToHunt(phase.id) else { return }
        let foundDate = phase.caughtDate ?? .distantPast
        let index = hunted.phases.filter { existing in
            (catchRepository.get(id: existing.catchId)?.caughtDate ?? .distantPast) <= foundDate
        }.count
        hunted.insertEarlierPhase(catchId: phase.id, encounters: max(phase.encounters, 0), at: index)
        pokemonRepository.save(hunted)
    }
}
