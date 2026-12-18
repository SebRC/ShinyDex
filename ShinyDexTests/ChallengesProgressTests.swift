import XCTest
@testable import ShinyDex

final class ChallengesProgressTests: XCTestCase {
    private func makeChallenge(letter: UnownLetter? = nil, startedDaysAgo days: Double = 0) -> UnownChallengeDetails {
        let unown = UnownChallengeDetails.Hunt(number: UnownLetter.unownNumber, pokemonName: "Unown", encounters: 0, isBeingHunted: false, linkableCatchCount: 0, linkedCatch: nil)
        return UnownChallengeDetails(id: UnownChallengeID(rawValue: UUID()), createdDate: Date(timeIntervalSinceNow: -days * 86_400), letter: letter, unown: unown, target: nil)
    }

    private func makeProgress(boards: Int = 0, lines: Int = 0, unownCount: Int = 0) -> ChallengesProgress {
        return ChallengesProgress(bingoBoardCount: boards, bingoLineCount: lines, unownChallenges: UnownChallengeOverview(challenges: (0..<unownCount).map { _ in makeChallenge() }))
    }

    func test_overallText_combinesTheChallengesThatWereStarted() {
        XCTAssertEqual(makeProgress().overallText, "Shiny Bingo and the Unown Challenge")
        XCTAssertEqual(makeProgress(boards: 1).overallText, "1 bingo board")
        XCTAssertEqual(makeProgress(unownCount: 1).overallText, "Hunting a shiny Unown")
        XCTAssertEqual(makeProgress(boards: 2, unownCount: 3).overallText, "2 bingo boards · 3 Unown challenges")
    }

    func test_bingoText_countsBoardsAndLines() {
        XCTAssertEqual(makeProgress().bingoText, "3×3, 4×4 and 5×5 shiny bingo boards")
        XCTAssertEqual(makeProgress(boards: 1).bingoText, "1 board")
        XCTAssertEqual(makeProgress(boards: 1, lines: 1).bingoText, "1 board · 1 bingo")
        XCTAssertEqual(makeProgress(boards: 2, lines: 12).bingoText, "2 boards · 12 bingos")
    }

    func test_everyUnownLetter_hasASymbol() {
        for letter in UnownLetter.all {
            XCTAssertNotNil(UIImage(systemName: letter.symbolName), letter.symbolName)
        }
    }

    func test_unownSymbol_showsTheNewestChallengesLetter() {
        let older = makeChallenge(letter: .letter("Q"), startedDaysAgo: 2)
        let newer = makeChallenge(letter: .letter("S"), startedDaysAgo: 1)

        XCTAssertEqual(UnownChallengeOverview(challenges: []).symbolName, "questionmark.square.fill")
        XCTAssertEqual(UnownChallengeOverview(challenges: [older, newer]).symbolName, "s.square.fill")
        XCTAssertEqual(UnownChallengeOverview(challenges: [older, makeChallenge()]).symbolName, "questionmark.square.fill")
    }
}
