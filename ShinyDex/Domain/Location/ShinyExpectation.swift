import Foundation

struct ShinyExpectation: Equatable {
    let targetSharePercent: Double
    let shinyOdds: Int

    init?(mix: WildEncounterMix, target: Int, shinyOdds: Int) {
        guard shinyOdds > 0, let targetRate = mix.shares.first(where: { $0.number == target })?.ratePercent, targetRate > 0 else { return nil }
        let encounterTotal = max(mix.shares.reduce(0) { $0 + $1.ratePercent }, 100)
        self.init(targetSharePercent: Double(targetRate) * 100 / Double(encounterTotal), shinyOdds: shinyOdds)
    }

    init(targetSharePercent: Double, shinyOdds: Int) {
        self.targetSharePercent = targetSharePercent
        self.shinyOdds = shinyOdds
    }

    var expectedEncounters: Int {
        return Int((Double(shinyOdds) * 100 / targetSharePercent).rounded())
    }

    var expectedPhases: Double {
        return 100 / targetSharePercent - 1
    }
}
