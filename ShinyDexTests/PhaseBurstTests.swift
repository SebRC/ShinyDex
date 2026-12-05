import XCTest
@testable import ShinyDex

final class PhaseBurstTests: XCTestCase {
    private let magikarp = 129, tentacool = 72, goldeen = 118

    func test_size_growsWithTheEncountersSinceThePreviousFind_withinBounds() {
        XCTAssertEqual(PhaseBurst.calculateSize(encountersSincePreviousFind: 0), PhaseBurst.smallestSize)
        XCTAssertEqual(PhaseBurst.calculateSize(encountersSincePreviousFind: 7), 3)
        XCTAssertEqual(PhaseBurst.calculateSize(encountersSincePreviousFind: 8), 4)
        XCTAssertEqual(PhaseBurst.calculateSize(encountersSincePreviousFind: 64), 5)
        XCTAssertEqual(PhaseBurst.calculateSize(encountersSincePreviousFind: 100_000), PhaseBurst.largestSize)
    }

    func test_bursts_followTheRateWeightedSequence_withoutRepeatingAcrossPhases() {
        let mix = WildEncounterMix(area: "Route 32", method: "Old Rod", shares: [WildEncounterMix.Share(number: magikarp, ratePercent: 70),
                                                                                WildEncounterMix.Share(number: tentacool, ratePercent: 20),
                                                                                WildEncounterMix.Share(number: goldeen, ratePercent: 10)])
        let sequence = mix.makeSequence(length: 30)

        let bursts = PhaseBurst.makeBursts(forFindsAt: [4, 70], from: sequence)

        XCTAssertEqual(bursts.map { $0.count }, [3, 5])
        XCTAssertEqual(bursts.flatMap { $0 }, Array(sequence.prefix(8)))
        XCTAssertGreaterThan(bursts.flatMap { $0 }.filter { $0 == magikarp }.count, 4)
    }

    func test_bursts_wrapAroundAShortSequence() {
        let bursts = PhaseBurst.makeBursts(forFindsAt: [1, 2], from: [magikarp, goldeen])

        XCTAssertEqual(bursts, [[magikarp, goldeen, magikarp], [goldeen, magikarp, goldeen]])
    }

    func test_noBursts_withoutAnEncounterMix() {
        XCTAssertEqual(PhaseBurst.makeBursts(forFindsAt: [10, 20], from: []), [[], []])
    }
}
