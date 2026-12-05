import XCTest
@testable import ShinyDex

final class PhaseTimelineTests: XCTestCase {
    private let first = UUID(), second = UUID(), earlier = UUID()

    func test_phasesCountedInTheTarget_keepTheirMarks_andTheTargetHoldsTheTotal() {
        let timeline = PhaseTimeline(targetEncounters: 1000, phases: [CatchPhase(catchId: first, foundAt: 300), CatchPhase(catchId: second, foundAt: 750)],
                                     encountersByPhase: [first: 300, second: 450])

        XCTAssertEqual(timeline.finds.map { $0.foundAt }, [300, 750])
        XCTAssertEqual(timeline.totalEncounters, 1000)
    }

    func test_aTargetCountedFromItsLatestPhase_addsThePhaseEncountersToTheTotal() {
        let timeline = PhaseTimeline(targetEncounters: 200, phases: [CatchPhase(catchId: first, foundAt: 300), CatchPhase(catchId: second, foundAt: 750)],
                                     encountersByPhase: [first: 300, second: 450])

        XCTAssertEqual(timeline.finds.map { $0.foundAt }, [300, 750])
        XCTAssertEqual(timeline.totalEncounters, 950)
    }

    func test_separateHunts_comeFirst_inTheGivenOrder() {
        let timeline = PhaseTimeline(targetEncounters: 1000, phases: [CatchPhase(catchId: earlier, foundAt: nil), CatchPhase(catchId: first, foundAt: 300)],
                                     encountersByPhase: [earlier: 400, first: 300])

        XCTAssertEqual(timeline.finds, [PhaseTimeline.Find(catchId: earlier, foundAt: 400), PhaseTimeline.Find(catchId: first, foundAt: 700)])
        XCTAssertEqual(timeline.totalEncounters, 1400)
        XCTAssertEqual(timeline.findMark(of: first), 700)
    }
}
