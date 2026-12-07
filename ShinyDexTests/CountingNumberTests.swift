import XCTest
@testable import ShinyDex

final class CountingNumberTests: XCTestCase {
    func testCountsUpOneAtATime() {
        XCTAssertEqual(CountingNumber.makeSteps(from: 0, to: 7), [1, 2, 3, 4, 5, 6, 7])
    }

    func testCountsDownOneAtATime() {
        XCTAssertEqual(CountingNumber.makeSteps(from: 10, to: 7), [9, 8, 7])
    }

    func testLargeJumpsTakeAtMostTwelveSteps() {
        let steps = CountingNumber.makeSteps(from: 100, to: 4100)
        XCTAssertEqual(steps.count, CountingNumber.mostSteps)
        XCTAssertEqual(steps.last, 4100)
        XCTAssertEqual(steps, steps.sorted())
    }

    func testNoStepsWhenUnchanged() {
        XCTAssertEqual(CountingNumber.makeSteps(from: 5, to: 5), [])
    }

    func testShowWithoutCountingRendersRightAway() {
        var rendered = [Int]()
        let number = CountingNumber { rendered.append($0) }
        number.show(3, counting: true)
        number.show(9, counting: false)
        XCTAssertEqual(rendered, [3, 9])
    }

    func testCountingRendersEveryStep() {
        var rendered = [Int]()
        let number = CountingNumber { rendered.append($0) }
        number.show(0, counting: false)
        number.show(7, counting: true)
        let finished = expectation(description: "counted to 7")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { finished.fulfill() }
        wait(for: [finished], timeout: 2)
        XCTAssertEqual(rendered, [0, 1, 2, 3, 4, 5, 6, 7])
    }
}
