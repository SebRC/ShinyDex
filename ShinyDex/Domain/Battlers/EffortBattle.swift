import Foundation

enum EffortItem: String, CaseIterable {
    case none
    case machoBrace
    case powerWeight
    case powerBracer
    case powerBelt
    case powerLens
    case powerBand
    case powerAnklet

    static let firstMachoBraceGeneration = 3
    static let firstPowerItemGeneration = 4

    var boostedStat: Stat? {
        switch self {
        case .none, .machoBrace: return nil
        case .powerWeight: return .hp
        case .powerBracer: return .attack
        case .powerBelt: return .defense
        case .powerLens: return .specialAttack
        case .powerBand: return .specialDefense
        case .powerAnklet: return .speed
        }
    }

    static func findItems(forGeneration generation: Int) -> [EffortItem] {
        if generation >= firstPowerItemGeneration { return allCases }
        return generation >= firstMachoBraceGeneration ? [.none, .machoBrace] : [.none]
    }
}

struct EffortBattle: Equatable {
    static let pokerusMultiplier = 2
    static let machoBraceMultiplier = 2
    static let largerPowerItemGeneration = 7
    static let powerItemBonus = 4
    static let largerPowerItemBonus = 8

    let opponentYield: EffortValues
    let item: EffortItem
    let hasPokerus: Bool
    let generation: Int

    var powerItemBonus: Int {
        return generation >= EffortBattle.largerPowerItemGeneration ? EffortBattle.largerPowerItemBonus : EffortBattle.powerItemBonus
    }

    func calculateGain() -> EffortValues {
        let amounts = Stat.allCases.map { stat -> Int in
            var amount = opponentYield[stat]
            if item.boostedStat == stat {
                amount += powerItemBonus
            }
            if item == .machoBrace {
                amount *= EffortBattle.machoBraceMultiplier
            }
            return hasPokerus ? amount * EffortBattle.pokerusMultiplier : amount
        }
        return EffortValues(values: amounts)
    }
}
