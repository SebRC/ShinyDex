import Foundation

enum PhaseBurst {
    static let smallestSize = 3
    static let largestSize = 6
    static let encounterDoublingsPerExtraPokemon = 3.0

    static func calculateSize(encountersSincePreviousFind: Int) -> Int {
        guard encountersSincePreviousFind > 1 else { return smallestSize }
        let extra = Int(log2(Double(encountersSincePreviousFind)) / encounterDoublingsPerExtraPokemon)
        return min(smallestSize + extra, largestSize)
    }

    static func makeBursts(forFindsAt marks: [Int], from wildSequence: [Int]) -> [[Int]] {
        guard !wildSequence.isEmpty else { return marks.map { _ in [] } }
        var cursor = 0
        var previousMark = 0
        return marks.map { mark in
            let size = calculateSize(encountersSincePreviousFind: max(mark - previousMark, 0))
            previousMark = max(mark, previousMark)
            defer { cursor += size }
            return (0..<size).map { wildSequence[(cursor + $0) % wildSequence.count] }
        }
    }
}
