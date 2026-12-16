import Foundation

struct LogCatchCommand {
    enum Outcome: Equatable {
        case caught(ball: String)
        case gotAway
    }

    let number: Int
    let outcome: Outcome
    let date: Date
    var formId: String? = nil
}

final class LogCatchHandler {
    private let forms: PokemonForms
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let ledgerRepository: EncounterLedgerRepository
    private let genders: PokemonGenders
    private let abilities: PokemonAbilities
    private let makeCurrentDate: () -> Date
    private let saveFileRules: CatchSaveFileRules?

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository, ledgerRepository: EncounterLedgerRepository, forms: PokemonForms = PokemonForms(),
         genders: PokemonGenders = PokemonGenders(), abilities: PokemonAbilities = PokemonAbilities(), saveFileRules: CatchSaveFileRules? = nil,
         makeCurrentDate: @escaping () -> Date = Date.init) {
        self.saveFileRules = saveFileRules
        self.forms = forms
        self.genders = genders
        self.abilities = abilities
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.ledgerRepository = ledgerRepository
        self.makeCurrentDate = makeCurrentDate
    }

    @discardableResult
    func handle(_ command: LogCatchCommand) -> CatchID? {
        guard let pokemon = pokemonRepository.get(number: command.number) else { return nil }
        let formId = forms.carryOver(command.formId, to: command.number)
        let ledger = ledgerRepository.get() ?? EncounterLedger(startingOn: makeCurrentDate())
        let found: Catch
        switch command.outcome {
        case .caught(let ball):
            found = Catch(pokemon: pokemon, caughtBall: ball, caughtDate: command.date, formId: formId)
        case .gotAway:
            found = Catch(pokemon: pokemon, caughtBall: CatchRules.noBall, caughtDate: command.date, isFailed: true, formId: formId)
        }
        found.encounterTotalAtFind = ledger.total
        found.encounters = pokemon.encountersThisPhase
        found.phases = pokemon.phases.map { CatchPhase(catchId: $0.catchId, foundAt: $0.encounters) }
        found.gender = genders.findFixedGender(of: command.number)
        found.ability = abilities.findFixedAbility(of: command.number, formId: formId, in: found.game)
        catchRepository.insert(found)
        guard catchRepository.save() else { return nil }
        saveFileRules?.placeNewCatch(found, on: makeCurrentDate())
        ledgerRepository.save(ledger)
        if (!pokemon.phases.isEmpty) {
            pokemon.phases = []
            pokemonRepository.save(pokemon)
        }
        if !found.isFailed {
            CaughtBallSync(catchRepository: catchRepository, pokemonRepository: pokemonRepository).sync(number: command.number)
        }
        return CatchID(rawValue: found.id)
    }
}
