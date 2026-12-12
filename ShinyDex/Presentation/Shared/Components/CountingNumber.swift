import UIKit

final class CountingNumber {
    static let stepInterval: TimeInterval = 0.05
    static let mostSteps = 12
    static let longestDuration = stepInterval * Double(mostSteps)

    fileprivate let render: (Int) -> Void
    fileprivate var timer: Timer?
    fileprivate var pendingValues = [Int]()
    fileprivate(set) var shownValue: Int?

    init(render: @escaping (Int) -> Void) {
        self.render = render
    }

    deinit {
        timer?.invalidate()
    }

    func show(_ value: Int, counting: Bool) {
        guard counting, let start = shownValue, start != value, !UIAccessibility.isReduceMotionEnabled else {
            jump(to: value)
            return
        }
        pendingValues = CountingNumber.makeSteps(from: start, to: value)
        guard timer == nil else { return }
        showNextStep()
        let timer = Timer(timeInterval: CountingNumber.stepInterval, repeats: true) { [weak self] _ in
            self?.showNextStep()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func reset() {
        stopCounting()
        shownValue = nil
    }

    static func makeSteps(from start: Int, to end: Int) -> [Int] {
        let distance = end - start
        let stepCount = min(abs(distance), mostSteps)
        guard stepCount > 0 else { return [] }
        return (1...stepCount).map { start + distance * $0 / stepCount }
    }

    fileprivate func jump(to value: Int) {
        stopCounting()
        shownValue = value
        render(value)
    }

    fileprivate func showNextStep() {
        guard !pendingValues.isEmpty else {
            stopCounting()
            return
        }
        let value = pendingValues.removeFirst()
        shownValue = value
        render(value)
    }

    fileprivate func stopCounting() {
        timer?.invalidate()
        timer = nil
        pendingValues = []
    }
}
