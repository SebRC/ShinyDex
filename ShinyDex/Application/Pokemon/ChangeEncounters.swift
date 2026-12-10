import Foundation

struct ChangeEncountersCommand {
    enum Change: Equatable {
        case increment
        case decrement
        case addIncrements(Int)
        case set(Int)

        var countsTowardsMilestones: Bool {
            switch self {
            case .increment: return true
            case .addIncrements(let times): return times > 0
            case .decrement, .set: return false
            }
        }
    }

    let number: Int
    let change: Change
}

final class ChangeEncountersHandler {
    private let pokemonRepository: PokemonRepository
    private let catchRepository: CatchRepository
    private let ledgerRepository: EncounterLedgerRepository
    private let dailyEncountersRepository: DailyEncountersRepository
    private let odds: OddsService
    private let calendar: Calendar
    private let makeCurrentDate: () -> Date

    init(pokemonRepository: PokemonRepository, catchRepository: CatchRepository, ledgerRepository: EncounterLedgerRepository,
         dailyEncountersRepository: DailyEncountersRepository, odds: OddsService, calendar: Calendar = .current, makeCurrentDate: @escaping () -> Date = Date.init) {
        self.pokemonRepository = pokemonRepository
        self.catchRepository = catchRepository
        self.ledgerRepository = ledgerRepository
        self.dailyEncountersRepository = dailyEncountersRepository
        self.odds = odds
        self.calendar = calendar
        self.makeCurrentDate = makeCurrentDate
    }

    @discardableResult
    func handle(_ command: ChangeEncountersCommand) -> ReachedMilestone? {
        guard let pokemon = pokemonRepository.get(number: command.number) else { return nil }
        let previousEncounters = pokemon.encounters
        switch command.change {
        case .increment:
            pokemon.encounters += pokemon.increment
        case .decrement:
            guard pokemon.encounters > 0 else { return nil }
            pokemon.encounters -= 1
        case .addIncrements(let times):
            pokemon.encounters = max(pokemon.encounters + times * pokemon.increment, 0)
        case .set(let encounters):
            pokemon.encounters = max(encounters, 0)
            if (pokemon.encounters == 0) {
                pokemon.phases = []
            }
        }
        pokemon.shinyOdds = odds.getShinyOdds(pokemon: pokemon)
        pokemonRepository.save(pokemon)
        recordInLedger(command.change, for: pokemon.number, from: previousEncounters, to: pokemon.encounters)
        guard command.change.countsTowardsMilestones else { return nil }
        let milestone = EncounterMilestone.findCrossed(from: pokemon.countEncountersThisPhase(from: previousEncounters), to: pokemon.encountersThisPhase, shinyOdds: pokemon.shinyOdds,
                                                       countsTowardsOdds: !pokemon.huntConfiguration.usesChain)
        return milestone.map { ReachedMilestone(number: pokemon.number, pokemonName: pokemon.name, milestone: $0) }
    }

    private func recordInLedger(_ change: ChangeEncountersCommand.Change, for number: Int, from previousEncounters: Int, to encounters: Int) {
        guard encounters != previousEncounters else { return }
        let now = makeCurrentDate()
        let ledger = ledgerRepository.get() ?? EncounterLedger(startingOn: now)
        let countedChange: Int
        switch change {
        case .increment, .set:
            countedChange = ledger.count(encounters - previousEncounters)
        case .addIncrements where encounters > previousEncounters:
            countedChange = ledger.count(encounters - previousEncounters)
        case .decrement, .addIncrements:
            let totalAtLatestFind = DryStreaks.findLatestLedgerTotalAtFind(in: catchRepository.getAll()) ?? 0
            countedChange = ledger.uncount(previousEncounters - encounters, keepingAtLeast: totalAtLatestFind)
        }
        ledgerRepository.save(ledger)
        recordForToday(countedChange, for: number, now: now)
    }

    private func recordForToday(_ countedChange: Int, for number: Int, now: Date) {
        guard countedChange != 0 else { return }
        let today = EncounterDay(containing: now, calendar: calendar)
        var encounters = dailyEncountersRepository.get(day: today) ?? DailyEncounters(day: today, count: 0)
        encounters.record(countedChange, for: number)
        dailyEncountersRepository.save(encounters)
    }
}
