import XCTest
@testable import ShinyDex

final class UnownChallengeTests: XCTestCase {
    private let squirtle = 6
    private let wartortle = 7
    private let blastoise = 8
    private let evolutions = Evolutions(evolvesFrom: [-1, 0, 1, -1, 3, 4, -1, 6, 7])

    private func makeCatch(_ number: Int, evolvedFrom: Int? = nil, formId: String? = nil, isFailed: Bool = false) -> Catch {
        let caught = Catch(number: number, caughtBall: "poke", game: .Heartgold, huntMethod: .Encounters, encounters: 10, isShinyCharmActive: false, caughtDate: nil, isFailed: isFailed)
        caught.evolvedFrom = evolvedFrom
        caught.formId = formId
        return caught
    }

    private func makeLookup(_ catches: Catch...) -> [UUID: Catch] {
        return Dictionary(uniqueKeysWithValues: catches.map { ($0.id, $0) })
    }

    // MARK: Letters

    func test_everyUnownFormInTheFormsData_hasALetter() throws {
        let forms = PokemonFormsLoader.load(from: BundleResourceLoader())
        let unown = try XCTUnwrap(forms.getForms(of: UnownLetter.unownNumber))
        let choices: [(id: String?, name: String)] = [(nil, try XCTUnwrap(unown.defaultName))] + unown.alternates.map { ($0.id, $0.name) }

        XCTAssertEqual(choices.count, 28)
        XCTAssertEqual(choices.map { UnownLetter(formId: $0.id)?.symbol }, choices.map { $0.name })
        XCTAssertEqual(Set(UnownLetter.all.map { $0.formId }), Set(choices.map { $0.id }))
    }

    func test_unknownForm_isNotALetter() {
        XCTAssertNil(UnownLetter(formId: "alola"))
        XCTAssertNil(UnownLetter(id: ""))
    }

    func test_letter_matchesNamesBeginningWithIt() {
        XCTAssertTrue(UnownLetter.letter("Q").matches("Quagsire"))
        XCTAssertFalse(UnownLetter.letter("Q").matches("Squirtle"))
        XCTAssertTrue(UnownLetter.letter("E").matches("Éclair"))
    }

    func test_punctuation_matchesEveryPokemon() {
        XCTAssertTrue(UnownLetter.exclamation.matches("Quagsire"))
        XCTAssertTrue(UnownLetter.question.matches("Bulbasaur"))
        XCTAssertTrue(UnownLetter.question.allowsAnyPokemon)
        XCTAssertFalse(UnownLetter.letter("A").allowsAnyPokemon)
    }

    func test_everyLetter_hasAtLeastOnePokemon() {
        let names = BundleResourceLoader().loadLines(ofTextResource: "allGens")
        for letter in UnownLetter.all {
            XCTAssertTrue(names.contains(where: letter.matches), letter.symbol)
        }
    }

    // MARK: Catches

    func test_targetCatch_countsWhenItWasTheTargetAtAnyStage() {
        let cases: [(caught: Catch, target: Int, counts: Bool)] = [
            (makeCatch(squirtle), squirtle, true),
            (makeCatch(blastoise, evolvedFrom: squirtle), squirtle, true),
            (makeCatch(blastoise, evolvedFrom: squirtle), wartortle, true),
            (makeCatch(blastoise, evolvedFrom: squirtle), blastoise, true),
            (makeCatch(squirtle), blastoise, false),
            (makeCatch(blastoise), squirtle, false),
            (makeCatch(blastoise, evolvedFrom: wartortle), squirtle, false),
            (makeCatch(squirtle, isFailed: true), squirtle, false)
        ]
        for (caught, target, counts) in cases {
            XCTAssertEqual(UnownChallenge.isCatch(caught, ofTarget: target, evolutions: evolutions), counts, "\(caught.number) from \(caught.evolvedFrom ?? -1) for \(target)")
        }
    }

    func test_letter_followsTheLinkedCatch_andIsRememberedWithoutIt() {
        let unown = makeCatch(UnownLetter.unownNumber, formId: "q")
        var challenge = UnownChallenge(createdDate: Date())
        challenge.linkUnown(unown.id, letter: .letter("Q"))

        XCTAssertEqual(challenge.findCurrentLetter(in: makeLookup(unown)), .letter("Q"))
        unown.formId = "exclamation"
        XCTAssertEqual(challenge.findCurrentLetter(in: makeLookup(unown)), .exclamation)
        XCTAssertEqual(challenge.findCurrentLetter(in: [:]), .letter("Q"))
    }

    func test_choosingAnotherTarget_dropsTheLinkedCatch() {
        let caught = makeCatch(squirtle)
        var challenge = UnownChallenge(createdDate: Date(), letter: .letter("S"), targetNumber: squirtle, targetCatchId: caught.id)

        challenge.chooseTarget(squirtle)
        XCTAssertEqual(challenge.targetCatchId, caught.id)
        challenge.chooseTarget(wartortle)
        XCTAssertNil(challenge.targetCatchId)
    }
}
