import Foundation

enum SafariLeadAbility: String, CaseIterable, Codable {
    case none
    case magnetPull
    case staticCharge
    case higherLevels
    case skipsWeakerPokemon
    case doublesEncounters
    case halvesEncounters
    case doublesBites
}

struct SafariLead: Codable, Equatable {
    static let levelRange = 1...100
    static let weakerPokemonGap = 5

    var level = 50
    var ability = SafariLeadAbility.none
    var usesRepel = false

    init(level: Int = 50, ability: SafariLeadAbility = .none, usesRepel: Bool = false) {
        self.level = level
        self.ability = ability
        self.usesRepel = usesRepel
    }

    mutating func setLevel(_ newLevel: Int) {
        level = min(max(newLevel, SafariLead.levelRange.lowerBound), SafariLead.levelRange.upperBound)
    }

    func doesRepelApply(to method: SafariEncounterMethod) -> Bool {
        return usesRepel && (method == .walking || method == .surfing)
    }

    func findEncounterRateMultiplier(for method: SafariEncounterMethod) -> Double {
        let isFishing = method != .walking && method != .surfing
        switch ability {
        case .doublesEncounters: return isFishing ? 1 : 2
        case .halvesEncounters: return isFishing ? 1 : 0.5
        case .doublesBites: return isFishing ? 2 : 1
        default: return 1
        }
    }
}

struct SafariEncounterOdds: Equatable {
    let slotChances: [Double]
    let encounterChance: Double
    let encounterRateMultiplier: Double

    var relativeSpeed: Double {
        return encounterChance * encounterRateMultiplier
    }

    static func calculate(for slots: [SafariEncounter], method: SafariEncounterMethod, lead: SafariLead, steel: Set<Int>, electric: Set<Int>) -> SafariEncounterOdds {
        guard !slots.isEmpty else { return SafariEncounterOdds(slotChances: [], encounterChance: 0, encounterRateMultiplier: 1) }
        var chances = findSlotChoiceChances(for: slots, lead: lead, steel: steel, electric: electric)
        if method == .walking && lead.ability == .higherLevels {
            chances = shiftTowardsHigherLevels(chances, in: slots)
        }
        let surviving = zip(chances, slots).map { chance, slot in chance * findSurvivalChance(of: slot, method: method, lead: lead) }
        return SafariEncounterOdds(slotChances: surviving, encounterChance: surviving.reduce(0, +), encounterRateMultiplier: lead.findEncounterRateMultiplier(for: method))
    }

    fileprivate static func findSlotChoiceChances(for slots: [SafariEncounter], lead: SafariLead, steel: Set<Int>, electric: Set<Int>) -> [Double] {
        let uniform = 1 / Double(slots.count)
        let favoured: Set<Int>
        switch lead.ability {
        case .magnetPull: favoured = steel
        case .staticCharge: favoured = electric
        default: return slots.map { _ in uniform }
        }
        let matching = slots.indices.filter { favoured.contains(slots[$0].number) }
        guard !matching.isEmpty, matching.count < slots.count else { return slots.map { _ in uniform } }
        return slots.indices.map { index in uniform / 2 + (matching.contains(index) ? 0.5 / Double(matching.count) : 0) }
    }

    fileprivate static func shiftTowardsHigherLevels(_ chances: [Double], in slots: [SafariEncounter]) -> [Double] {
        var shifted = chances.map { $0 / 2 }
        for index in slots.indices {
            var chosen = index
            for candidate in slots.indices where slots[candidate].number == slots[chosen].number && slots[candidate].level > slots[chosen].level {
                chosen = candidate
            }
            shifted[chosen] += chances[index] / 2
        }
        return shifted
    }

    fileprivate static func findSurvivalChance(of slot: SafariEncounter, method: SafariEncounterMethod, lead: SafariLead) -> Double {
        if lead.doesRepelApply(to: method) && lead.level > slot.level {
            return 0
        }
        if lead.ability == .skipsWeakerPokemon && lead.level > SafariLead.weakerPokemonGap && slot.level <= lead.level - SafariLead.weakerPokemonGap {
            return 0.5
        }
        return 1
    }
}
