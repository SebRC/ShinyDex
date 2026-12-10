import XCTest
@testable import ShinyDex

final class EvolutionTreeTests: XCTestCase {
    private let eevee = 132
    private let vaporeon = 133
    private let jolteon = 134
    private let flareon = 135
    private let snorlax = 142
    private let espeon = 195
    private let umbreon = 196
    private let munchlax = 445
    private let leafeon = 469
    private let glaceon = 470
    private let sylveon = 699
    private let day = Date(timeIntervalSince1970: 1_700_000_000)

    private var pokemon: InMemoryPokemonRepository!
    private var catches: InMemoryCatchRepository!
    private var scopeReader: HuntingScopeReader!

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: (0..<700).map { "Pokémon \($0)" })
        catches = InMemoryCatchRepository()
        scopeReader = HuntingScopeReader(keyValueStore: InMemoryKeyValueStore(), saveFileRepository: InMemorySaveFileRepository())
    }

    private func makeHandler() -> GetEvolutionTreeHandler {
        var evolvesFrom = Array(repeating: -1, count: 700)
        for evolution in [vaporeon, jolteon, flareon, espeon, umbreon, leafeon, glaceon, sylveon] {
            evolvesFrom[evolution] = eevee
        }
        evolvesFrom[snorlax] = munchlax
        let methods = EvolutionMethods(methodsByNumber: [
            vaporeon: EvolutionMethod(kind: .item, item: EvolutionItem(id: "water-stone", name: "Water Stone")),
            espeon: EvolutionMethod(kind: .friendship, timeOfDay: "day")
        ])
        return GetEvolutionTreeHandler(pokemonRepository: pokemon, catchRepository: catches, evolutions: Evolutions(evolvesFrom: evolvesFrom),
                                       evolutionMethods: methods, availability: GameAvailability(), scopeReader: scopeReader)
    }

    func test_branchingLine_startsAtTheFirstStage_withEveryEvolutionUnderIt() {
        let tree = makeHandler().handle(GetEvolutionTreeQuery(number: jolteon))

        XCTAssertEqual(tree.firstStages.map(\.number), [eevee])
        XCTAssertEqual(tree.firstStages[0].evolutions.map(\.number), [vaporeon, jolteon, flareon, espeon, umbreon, leafeon, glaceon, sylveon])
        XCTAssertEqual(tree.outsideScopeCount, 0)
        XCTAssertEqual(tree.stageCount, 9)
    }

    func test_stages_sayHowTheyEvolve_andWhetherTheyreCaught() {
        catches.insert(Catch(number: jolteon, caughtBall: "poke", game: .Platinum, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false, caughtDate: day))

        let evolutions = makeHandler().handle(GetEvolutionTreeQuery(number: eevee)).firstStages[0].evolutions

        XCTAssertEqual(evolutions[0].step, EvolutionStep(kind: .item, itemId: "water-stone", itemName: "Water Stone"))
        XCTAssertEqual(evolutions[3].step, EvolutionStep(kind: .friendship, timeOfDay: "day"))
        XCTAssertEqual(evolutions.filter(\.isCaught).map(\.number), [jolteon])
        XCTAssertEqual(makeHandler().handle(GetEvolutionTreeQuery(number: eevee)).caughtCount, 1)
    }

    func test_speciesOutsideTheScope_areHidden_andCounted() {
        scopeReader.write(HuntingScope(mode: .upToGeneration(4), isFullOddsOnly: false))

        let tree = makeHandler().handle(GetEvolutionTreeQuery(number: eevee))

        XCTAssertFalse(tree.firstStages[0].evolutions.map(\.number).contains(sylveon))
        XCTAssertEqual(tree.outsideScopeCount, 1)
    }

    func test_unhidingTheScope_showsThemMarkedAsOutside() {
        scopeReader.write(HuntingScope(mode: .upToGeneration(4), isFullOddsOnly: false))

        let tree = makeHandler().handle(GetEvolutionTreeQuery(number: eevee, includesOutsideScope: true))

        let sylveonStage = tree.firstStages[0].evolutions.last
        XCTAssertEqual(sylveonStage?.number, sylveon)
        XCTAssertEqual(sylveonStage?.isInScope, false)
        XCTAssertEqual(tree.firstStages[0].isInScope, true)
    }

    func test_aHiddenFirstStage_leavesItsEvolutionsAsTheFirstStages() {
        scopeReader.write(HuntingScope(mode: .upToGeneration(3), isFullOddsOnly: false))

        let tree = makeHandler().handle(GetEvolutionTreeQuery(number: snorlax))

        XCTAssertEqual(tree.firstStages.map(\.number), [snorlax])
        XCTAssertEqual(tree.outsideScopeCount, 1)
    }

    func test_singleStageSpecies_isATreeOfOne() {
        let tree = makeHandler().handle(GetEvolutionTreeQuery(number: 0))

        XCTAssertEqual(tree.firstStages.map(\.number), [0])
        XCTAssertEqual(tree.stageCount, 1)
    }
}
