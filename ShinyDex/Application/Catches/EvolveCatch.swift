import Foundation

struct EvolveCatchCommand {
    let catchId: CatchID
    let targetNumber: Int
}

final class EvolveCatchHandler {
    private let forms: PokemonForms
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let abilities: PokemonAbilities
    private let genders: PokemonGenders
    private let evolutions: Evolutions

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository, evolutions: Evolutions, forms: PokemonForms = PokemonForms(), abilities: PokemonAbilities = PokemonAbilities(),
         genders: PokemonGenders = PokemonGenders()) {
        self.forms = forms
        self.evolutions = evolutions
        self.genders = genders
        self.abilities = abilities
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
    }

    func handle(_ command: EvolveCatchCommand) throws {
        guard let caught = catchRepository.get(id: command.catchId.rawValue) else { throw CatchUpdateError.notFound }
        let previousNumber = caught.number
        let originalNumber = caught.evolvedFrom ?? caught.number
        let previousForm = PokemonAbilities.Key(number: caught.number, formId: caught.formId)
        caught.formId = forms.carryOver(caught.formId, to: command.targetNumber)
        caught.ability = abilities.carryOver(caught.ability, from: previousForm, to: PokemonAbilities.Key(number: command.targetNumber, formId: caught.formId), in: caught.game)
        caught.number = command.targetNumber
        caught.gender = genders.resolve(caught.gender, for: command.targetNumber)
        caught.evolvedFrom = evolutions.isEarlierStage(originalNumber, of: command.targetNumber) ? originalNumber : nil
        catchRepository.update(caught)
        guard catchRepository.save() else { throw CatchUpdateError.saveFailed }
        let sync = CaughtBallSync(catchRepository: catchRepository, pokemonRepository: pokemonRepository)
        sync.sync(number: previousNumber)
        sync.sync(number: command.targetNumber)
    }
}
