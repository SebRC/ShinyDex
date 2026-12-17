import Foundation

struct EffortYields {
    private let yieldsByNumber: [Int: EffortValues]

    init(yieldsByNumber: [Int: EffortValues] = [:]) {
        self.yieldsByNumber = yieldsByNumber
    }

    func findYield(of number: Int) -> EffortValues {
        return yieldsByNumber[number] ?? EffortValues()
    }

    func findAmount(givenOnlyTo stat: Stat, by number: Int) -> Int {
        let yield = findYield(of: number)
        return yield.total == yield[stat] ? yield[stat] : 0
    }

    func findNumbers(givingOnly stat: Stat) -> [Int] {
        return yieldsByNumber.keys.filter { findAmount(givenOnlyTo: stat, by: $0) > 0 }.sorted()
    }
}

extension Games {
    static let gamesWithoutEffortValues: Set<Games> = [.Red, .Blue, .Yellow, .Gold, .Silver, .Crystal, .LetsGoPikachu, .LetsGoEevee, .LegendsArceus]

    var givesEffortValues: Bool {
        return !Games.gamesWithoutEffortValues.contains(self)
    }
}
