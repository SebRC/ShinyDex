import Foundation

struct StartUnownChallengeHuntCommand {
    let number: Int
}

final class StartUnownChallengeHuntHandler {
    static let huntName = "Unown Challenge"

    private let huntRepository: HuntRepository
    private let pokemonRepository: PokemonRepository
    private let createHunt: CreateHuntHandler
    private let addPokemonToHunt: AddPokemonToHuntHandler

    init(huntRepository: HuntRepository, pokemonRepository: PokemonRepository, createHunt: CreateHuntHandler, addPokemonToHunt: AddPokemonToHuntHandler) {
        self.huntRepository = huntRepository
        self.pokemonRepository = pokemonRepository
        self.createHunt = createHunt
        self.addPokemonToHunt = addPokemonToHunt
    }

    func handle(_ command: StartUnownChallengeHuntCommand) {
        guard pokemonRepository.get(number: command.number)?.isBeingHunted == false else { return }
        let name = StartUnownChallengeHuntHandler.huntName
        if let hunt = huntRepository.getAll().first(where: { $0.name == name }) {
            addPokemonToHunt.handle(AddPokemonToHuntCommand(huntId: HuntID(rawValue: hunt.id), number: command.number))
        }
        else {
            createHunt.handle(CreateHuntCommand(name: name, pokemonNumbers: [command.number]))
        }
    }
}
