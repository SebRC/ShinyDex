import XCTest
@testable import ShinyDex

final class PhaseTrackerStatsTests: XCTestCase {
    private var pokemon: InMemoryPokemonRepository!
    private let calendar = Calendar(identifier: .gregorian)
    private let today = EncounterDay(year: 2026, month: 12, day: 10)

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: ["Bulbasaur"])
        let hunted = pokemon.get(number: 0)!
        hunted.huntConfiguration = HuntConfiguration(game: .Scarlet, generation: 9, huntMethod: .Encounters, isShinyCharmActive: false)
        hunted.shinyOdds = OddsService().getShinyOdds(pokemon: hunted)
        pokemon.save(hunted)
    }

    private func setEncounters(_ encounters: Int, phaseStarts: [Int]) {
        let hunted = pokemon.get(number: 0)!
        hunted.encounters = encounters
        hunted.phases = phaseStarts.map { HuntPhase(catchId: UUID(), encounters: $0) }
        pokemon.save(hunted)
    }

    private func makeDetails() -> PokemonDetails {
        return GetPokemonDetailsHandler(pokemonRepository: pokemon, catchRepository: InMemoryCatchRepository(), odds: OddsService(), probability: ProbabilityService())
            .handle(GetPokemonDetailsQuery(number: 0))!
    }

    func test_chanceSoFar_countsOnlyTheCurrentPhase() {
        setEncounters(10_500, phaseStarts: [6_000, 10_000])

        let details = makeDetails()

        XCTAssertEqual(details.encountersThisPhase, 500)
        XCTAssertEqual(details.probability, Double.getProbability(encounters: 500, odds: 4096), accuracy: 0.0001)
    }

    func test_counterText_showsThePhaseFirst_andTheTotalSecond() {
        setEncounters(10_500, phaseStarts: [6_000, 10_000])

        let counter = HuntCounterText(pokemon: makeDetails())

        XCTAssertEqual(counter.primary, HuntCounterText.Line(label: "Phase 3 encounters", value: 500))
        XCTAssertNil(counter.secondary)
        XCTAssertEqual(counter.total, HuntCounterText.Line(label: "Total", value: 10_500))
    }

    func test_counterText_withoutPhases_showsEncountersOnly() {
        setEncounters(300, phaseStarts: [])

        XCTAssertEqual(HuntCounterText(pokemon: makeDetails()), HuntCounterText(primary: .init(label: "Encounters", value: 300), secondary: nil))
    }

    func test_oddsMilestones_areCountedFromThePhaseStart() {
        setEncounters(10_000 + 4_095, phaseStarts: [10_000])

        let milestone = ChangeEncountersHandler(pokemonRepository: pokemon, catchRepository: InMemoryCatchRepository(), ledgerRepository: InMemoryEncounterLedgerRepository(),
                                                dailyEncountersRepository: InMemoryDailyEncountersRepository(), odds: OddsService())
            .handle(ChangeEncountersCommand(number: 0, change: .increment))

        XCTAssertEqual(milestone?.kind, .oddsMultiple(1))
    }

    func test_oddsCurveAndForecast_startFromThePhase() {
        setEncounters(10_096, phaseStarts: [10_000])
        let days = InMemoryDailyEncountersRepository()
        days.save(DailyEncounters(day: today, count: 500, countsByPokemon: [0: 500]))
        let forecast = GetHuntForecastHandler(pokemonRepository: pokemon, dailyEncountersRepository: days, odds: OddsService(), calendar: calendar,
                                              makeCurrentDate: { self.today.makeDate(in: self.calendar)! })
        let curve = GetOddsCurveHandler(pokemonRepository: pokemon, odds: OddsService(), probability: ProbabilityService(), getHuntForecast: forecast)

        XCTAssertEqual(forecast.handle(GetHuntForecastQuery(number: 0))?.daysToOdds, 8)
        XCTAssertEqual(curve.handle(GetOddsCurveQuery(number: 0))?.current.encounters, 96)
    }
}
