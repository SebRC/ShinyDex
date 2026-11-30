import Foundation

struct SafariZoneOverview: Equatable {
    let slots: [SafariSlotSummary]
    let timeOfDay: SafariTimeOfDay
    let method: SafariEncounterMethod
    let lead: SafariLead
}

struct SafariSlotSummary: Equatable {
    let slot: Int
    let area: SafariArea
    let objectCounts: [SafariObjectType: Int]
    let days: Int
    let hasWater: Bool
    let encounters: [SafariEncounterRow]
    let relativeSpeed: Double
}

struct SafariEncounterRow: Equatable {
    let number: Int
    let name: String
    let percent: Double
    let basePercent: Double
    let minLevel: Int
    let maxLevel: Int
    let isBonus: Bool

    var isBlocked: Bool {
        return percent == 0
    }
}

struct SafariAreaDetails: Equatable {
    let slot: Int
    let area: SafariArea
    let objectCounts: [SafariObjectType: Int]
    let objectCount: Int
    let maximumObjects: Int
    let days: Int
    let maximumDays: Int
    let points: [SafariObjectType: Int]
    let pointsPerObject: [SafariObjectType: Int]
    let daysUntilNextPoint: [SafariObjectType: Int]
    let hasWater: Bool
    let timeOfDay: SafariTimeOfDay
    let method: SafariEncounterMethod
    let lead: SafariLead
    let relativeSpeed: Double
    let encounters: [SafariEncounterRow]
    let lockedBonuses: [SafariLockedBonus]
    let repelOptions: [SafariRepelOption]
}

struct SafariRepelOption: Equatable {
    let level: Int
    let relativeSpeed: Double
    let remaining: [SafariEncounterRow]
    let isSelected: Bool
}

struct SafariLockedBonus: Equatable {
    let number: Int
    let name: String
    let level: Int
    let requirements: [SafariRequirement]
}

struct SafariRequirement: Equatable {
    let type: SafariObjectType
    let points: Int
    let currentPoints: Int
    let objectsNeeded: Int
    let currentObjects: Int

    var isMet: Bool {
        return currentPoints >= points
    }
}

enum SafariZoneKeys {
    static let plan = "safariZonePlan"
}

struct SafariZonePlanStorage {
    let keyValueStore: KeyValueStore

    func loadPlan() -> SafariZonePlan {
        guard let json = keyValueStore.getString(forKey: SafariZoneKeys.plan), let data = json.data(using: .utf8),
              let plan = try? JSONDecoder().decode(SafariZonePlan.self, from: data), plan.isValid else {
            return SafariZonePlan.starting
        }
        return plan
    }

    func savePlan(_ plan: SafariZonePlan) {
        guard let data = try? JSONEncoder().encode(plan) else { return }
        keyValueStore.setString(String(data: data, encoding: .utf8), forKey: SafariZoneKeys.plan)
    }
}

struct SafariEncounterReport {
    let rows: [SafariEncounterRow]
    let relativeSpeed: Double
}

struct SafariRepelOptionFinder {
    let mapper: SafariEncounterRowMapper

    func findOptions(for slots: [SafariSlot], method: SafariEncounterMethod, lead: SafariLead) -> [SafariRepelOption] {
        guard SafariLead(usesRepel: true).doesRepelApply(to: method) else { return [] }
        let levels = Set(slots.map { $0.encounter.level }).sorted()
        return levels.dropFirst().map { level in
            var trial = lead
            trial.setLevel(level)
            trial.usesRepel = true
            let report = mapper.makeReport(of: slots, method: method, lead: trial)
            return SafariRepelOption(level: level, relativeSpeed: report.relativeSpeed, remaining: report.rows.filter { !$0.isBlocked },
                                     isSelected: lead.usesRepel && lead.level == level)
        }
    }
}

struct SafariEncounterRowMapper {
    let namesByNumber: [Int: String]
    let encounters: SafariZoneEncounters

    fileprivate struct RowKey: Hashable {
        let number: Int
        let isBonus: Bool
    }

    func makeReport(of slots: [SafariSlot], method: SafariEncounterMethod, lead: SafariLead) -> SafariEncounterReport {
        let found = slots.map { $0.encounter }
        let odds = SafariEncounterOdds.calculate(for: found, method: method, lead: lead, steel: encounters.steel, electric: encounters.electric)
        let baseOdds = SafariEncounterOdds.calculate(for: found, method: method, lead: SafariLead(), steel: encounters.steel, electric: encounters.electric)
        var order = [RowKey]()
        var grouped = [RowKey: [Int]]()
        for (index, slot) in slots.enumerated() {
            let key = RowKey(number: slot.encounter.number, isBonus: slot.isBonus)
            if grouped[key] == nil {
                order.append(key)
            }
            grouped[key, default: []].append(index)
        }
        let rows = order.compactMap { key -> SafariEncounterRow? in
            guard let indices = grouped[key] else { return nil }
            let reachable = indices.filter { odds.slotChances[$0] > 0 }
            let levels = (reachable.isEmpty ? indices : reachable).map { slots[$0].encounter.level }
            return SafariEncounterRow(number: key.number, name: namesByNumber[key.number] ?? "#\(key.number + 1)",
                                      percent: findShare(of: indices, in: odds), basePercent: findShare(of: indices, in: baseOdds),
                                      minLevel: levels.min() ?? 0, maxLevel: levels.max() ?? 0, isBonus: key.isBonus)
        }
        let sorted = rows.sorted { ($0.isBonus ? 0 : 1, -$0.percent, -$0.basePercent, $0.number) < ($1.isBonus ? 0 : 1, -$1.percent, -$1.basePercent, $1.number) }
        return SafariEncounterReport(rows: sorted, relativeSpeed: slots.isEmpty ? 0 : odds.relativeSpeed)
    }

    fileprivate func findShare(of indices: [Int], in odds: SafariEncounterOdds) -> Double {
        guard odds.encounterChance > 0 else { return 0 }
        return indices.reduce(0) { $0 + odds.slotChances[$1] } / odds.encounterChance * 100
    }
}
