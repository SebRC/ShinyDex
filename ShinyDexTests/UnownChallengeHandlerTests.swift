import XCTest
@testable import ShinyDex

final class UnownChallengeHandlerTests: XCTestCase {
    private let squirtle = 6
    private let unown = UnownLetter.unownNumber
    private let quagsire = 194
    private let calendar = Calendar(identifier: .gregorian)

    private var pokemon: InMemoryPokemonRepository!
    private var catches: InMemoryCatchRepository!
    private var hunts: InMemoryHuntRepository!
    private var challenges: InMemoryUnownChallengeRepository!
    private var scopeReader: HuntingScopeReader!

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: BundleResourceLoader().loadLines(ofTextResource: "allGens"))
        catches = InMemoryCatchRepository()
        hunts = InMemoryHuntRepository()
        challenges = InMemoryUnownChallengeRepository()
        scopeReader = HuntingScopeReader(keyValueStore: InMemoryKeyValueStore(), saveFileRepository: InMemorySaveFileRepository())
    }

    private func makeDate(year: Int, month: Int = 6) -> Date {
        return DateComponents(calendar: calendar, year: year, month: month, day: 15).date!
    }

    private func addCatch(_ number: Int, formId: String? = nil, year: Int? = 2026, encounters: Int = 100, isFailed: Bool = false) -> CatchID {
        let caught = Catch(number: number, caughtBall: "poke", game: .Heartgold, huntMethod: .Encounters, encounters: encounters, isShinyCharmActive: false,
                           caughtDate: year.map { makeDate(year: $0) }, isFailed: isFailed)
        caught.formId = formId
        catches.insert(caught)
        catches.save()
        return CatchID(rawValue: caught.id)
    }

    private func makeReader() -> UnownChallengeReader {
        return UnownChallengeReader(challengeRepository: challenges, catchRepository: catches, pokemonRepository: pokemon, evolutions: Evolutions(evolvesFrom: []),
                                    forms: PokemonFormsLoader.load(from: BundleResourceLoader()))
    }

    @discardableResult
    private func start(year: Int = 2026) -> UnownChallengeID {
        return StartUnownChallengeHandler(challengeRepository: challenges, makeCurrentDate: { self.makeDate(year: year) }).handle(StartUnownChallengeCommand())
    }

    private func findOnlyChallenge() throws -> UnownChallengeID {
        XCTAssertEqual(challenges.getAll().count, 1)
        return UnownChallengeID(rawValue: try XCTUnwrap(challenges.getAll().first).id)
    }

    private func update(_ change: UpdateUnownChallengeCommand.Change, on challengeId: UnownChallengeID? = nil) throws {
        let updateCatch = UpdateCatchHandler(catchRepository: catches, pokemonRepository: pokemon, forms: PokemonFormsLoader.load(from: BundleResourceLoader()))
        try UpdateUnownChallengeHandler(challengeRepository: challenges, updateCatch: updateCatch)
            .handle(UpdateUnownChallengeCommand(challengeId: try challengeId ?? findOnlyChallenge(), change: change))
    }

    private func getDetails(_ challengeId: UnownChallengeID? = nil) throws -> UnownChallengeDetails {
        return try XCTUnwrap(GetUnownChallengeHandler(reader: makeReader()).handle(GetUnownChallengeQuery(challengeId: try challengeId ?? findOnlyChallenge())))
    }

    private func getLinkable(_ step: UnownChallengeStep, for challengeId: UnownChallengeID? = nil) throws -> [CatchID] {
        return GetLinkableUnownChallengeCatchesHandler(reader: makeReader())
            .handle(GetLinkableUnownChallengeCatchesQuery(challengeId: try challengeId ?? findOnlyChallenge(), step: step)).map { $0.id }
    }

    private func getOverview() -> UnownChallengeOverview {
        return GetUnownChallengesHandler(reader: makeReader()).handle(GetUnownChallengesQuery())
    }

    private func complete(_ challengeId: UnownChallengeID, year: Int) throws {
        try update(.setLetter(.letter("Q")), on: challengeId)
        try update(.chooseTarget(number: quagsire), on: challengeId)
        try update(.linkTarget(addCatch(quagsire, year: year)), on: challengeId)
    }

    private func getCandidates(_ letter: UnownLetter) -> [UnownTargetCandidate] {
        return GetUnownTargetCandidatesHandler(pokemonRepository: pokemon, catchRepository: catches, availability: GameAvailabilityLoader.load(from: BundleResourceLoader()), scopeReader: scopeReader)
            .handle(GetUnownTargetCandidatesQuery(letter: letter))
    }

    // MARK: Progress

    func test_challenge_goesFromUnownToComplete() throws {
        start()
        XCTAssertEqual(try getDetails().stage, .huntingUnown)

        try update(.linkUnown(addCatch(unown, formId: "q", encounters: 300), letter: .letter("Q")))
        XCTAssertEqual(try getDetails().stage, .choosingTarget)
        XCTAssertEqual(try getDetails().letter, .letter("Q"))

        try update(.chooseTarget(number: quagsire))
        XCTAssertEqual(try getDetails().stage, .huntingTarget)
        XCTAssertEqual(try getDetails().target?.pokemonName, "Quagsire")

        try update(.linkTarget(addCatch(quagsire, encounters: 1200)))
        XCTAssertEqual(try getDetails().stage, .complete)
        XCTAssertEqual(try getDetails().totalEncounters, 1500)
    }

    func test_linkingAnUnownWithoutALetter_recordsItOnTheCatch() throws {
        start()
        let caught = addCatch(unown)

        try update(.linkUnown(caught, letter: .question))

        XCTAssertEqual(catches.get(id: caught.rawValue)?.formId, "question")
        XCTAssertEqual(try getDetails().letter, .question)
    }

    func test_changingTheLetter_changesTheLinkedCatch_andAsksForAnotherTarget() throws {
        start()
        let caught = addCatch(unown, formId: "q")
        try update(.linkUnown(caught, letter: .letter("Q")))
        try update(.chooseTarget(number: quagsire))

        try update(.setLetter(.letter("A")))

        XCTAssertNil(catches.get(id: caught.rawValue)?.formId)
        XCTAssertEqual(try getDetails().stage, .choosingTarget)
        XCTAssertNil(try getDetails().target)
    }

    func test_letterCanBeSetWithoutACatch() throws {
        start()
        try update(.setLetter(.letter("S")))

        XCTAssertEqual(try getDetails().stage, .choosingTarget)
        XCTAssertNil(try getDetails().unown.linkedCatch)
    }

    func test_deletingTheCatches_keepsTheLetterButReopensTheTarget() throws {
        start()
        try update(.linkUnown(addCatch(unown, formId: "q"), letter: .letter("Q")))
        try update(.chooseTarget(number: quagsire))
        try update(.linkTarget(addCatch(quagsire)))
        catches.getAll().forEach(catches.delete)
        catches.save()

        XCTAssertEqual(try getDetails().letter, .letter("Q"))
        XCTAssertEqual(try getDetails().stage, .huntingTarget)
        try update(.setLetter(.question))
        XCTAssertEqual(try getDetails().letter, .question, "The letter can still be changed")
    }

    func test_resettingTheUnown_startsOver() throws {
        start()
        try update(.linkUnown(addCatch(unown, formId: "q"), letter: .letter("Q")))
        try update(.resetUnown)

        XCTAssertEqual(try getDetails().stage, .huntingUnown)
    }

    func test_linkingAMissingUnown_failsAndLeavesTheChallengeAlone() throws {
        start()
        XCTAssertThrowsError(try update(.linkUnown(CatchID(rawValue: UUID()), letter: .letter("Q"))))
        XCTAssertEqual(try getDetails().stage, .huntingUnown)
    }

    // MARK: Linkable catches

    func test_linkableUnown_putTheNewestFirst_andLeaveOutUsedAndFailedOnes() throws {
        let used = addCatch(unown, formId: "b", year: 2025)
        let older = addCatch(unown, formId: "c", year: 2024)
        let newer = addCatch(unown, formId: "d", year: 2027)
        _ = addCatch(unown, formId: "f", isFailed: true)
        _ = addCatch(squirtle)
        let first = start()
        let second = start()
        try update(.linkUnown(used, letter: .letter("B")), on: first)

        XCTAssertEqual(try getLinkable(.unown, for: second), [newer, older])
        XCTAssertEqual(try getLinkable(.unown, for: first), [newer, used, older], "The linked catch stays selectable")
    }

    func test_linkableTargets_areCatchesOfTheTarget() throws {
        let caught = addCatch(quagsire)
        _ = addCatch(squirtle)
        start()
        XCTAssertEqual(try getLinkable(.target), [])
        try update(.setLetter(.letter("Q")))
        try update(.chooseTarget(number: quagsire))

        XCTAssertEqual(try getLinkable(.target), [caught])
        XCTAssertEqual(try getDetails().target?.linkableCatchCount, 1)
    }

    // MARK: Candidates

    func test_candidates_beginWithTheLetter_andShowWhatIsCaught() {
        _ = addCatch(quagsire)
        let candidates = getCandidates(.letter("Q"))

        XCTAssertTrue(candidates.allSatisfy { $0.name.hasPrefix("Q") && $0.isInScope })
        XCTAssertEqual(candidates.first { $0.number == quagsire }?.catchCount, 1)
    }

    func test_candidates_outsideTheHuntingScope_areMarked() {
        scopeReader.write(HuntingScope(mode: .upToGeneration(2), isFullOddsOnly: false))
        let candidates = getCandidates(.letter("Q"))

        XCTAssertEqual(candidates.filter { $0.isInScope }.map { $0.name }.sorted(), ["Quagsire", "Quilava", "Qwilfish"])
        XCTAssertTrue(candidates.contains { $0.name == "Quaxly" && !$0.isInScope })
    }

    func test_everyLetter_hasAHuntableCandidate() {
        for letter in UnownLetter.all {
            XCTAssertFalse(getCandidates(letter).isEmpty, letter.symbol)
        }
        XCTAssertGreaterThan(getCandidates(.question).count, 500)
    }

    // MARK: Several challenges

    func test_anyNumberOfChallenges_canBeStartedAndRunSideBySide() throws {
        let first = start()
        let second = start()
        start()
        try update(.setLetter(.letter("S")), on: first)

        XCTAssertEqual(getOverview().inProgress.count, 3)
        XCTAssertEqual(try getDetails(first).letter, .letter("S"))
        XCTAssertNil(try getDetails(second).letter)
    }

    func test_overview_splitsByProgress_withTheNewestFirst() throws {
        let finishedLast = start(year: 2020)
        let finishedFirst = start(year: 2021)
        let older = start(year: 2022)
        let newer = start(year: 2023)
        try complete(finishedLast, year: 2025)
        try complete(finishedFirst, year: 2024)

        XCTAssertEqual(getOverview().inProgress.map { $0.id }, [newer, older])
        XCTAssertEqual(getOverview().completed.map { $0.id }, [finishedLast, finishedFirst])
    }

    func test_overviewText_summarisesProgress() throws {
        XCTAssertNil(getOverview().summaryText)
        try complete(start(), year: 2026)
        XCTAssertEqual(getOverview().summaryText, "1 complete")
        start()
        XCTAssertEqual(getOverview().summaryText, "Hunting a shiny Unown · 1 complete")
        start()
        XCTAssertEqual(getOverview().summaryText, "2 in progress · 1 complete")
    }

    func test_deletingAChallenge_keepsTheOthers() {
        let deleted = start()
        let kept = start()
        DeleteUnownChallengeHandler(challengeRepository: challenges).handle(DeleteUnownChallengeCommand(challengeId: deleted))

        XCTAssertEqual(challenges.getAll().map { $0.id }, [kept.rawValue])
    }

    // MARK: Hunts

    func test_startingBothHunts_putsThemInOneHunt() {
        let handler = StartUnownChallengeHuntHandler(huntRepository: hunts, pokemonRepository: pokemon, createHunt: CreateHuntHandler(huntRepository: hunts, pokemonRepository: pokemon),
                                                     addPokemonToHunt: AddPokemonToHuntHandler(huntRepository: hunts, pokemonRepository: pokemon))
        handler.handle(StartUnownChallengeHuntCommand(number: unown))
        handler.handle(StartUnownChallengeHuntCommand(number: quagsire))
        handler.handle(StartUnownChallengeHuntCommand(number: quagsire))

        XCTAssertEqual(hunts.getAll().map { $0.name }, ["Unown Challenge"])
        XCTAssertEqual(hunts.getAll().first?.indexes.sorted(), [quagsire, unown])
        XCTAssertEqual(pokemon.get(number: unown)?.isBeingHunted, true)
    }
}
