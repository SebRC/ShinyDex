import Foundation

struct SafariAreaSetup: Codable, Equatable {
    static let maximumObjects = 30

    var objectCounts: [SafariObjectType: Int] = [:]
    var days = 0

    var objectCount: Int {
        return objectCounts.values.reduce(0, +)
    }

    var points: [SafariObjectType: Int] {
        return SafariObjectPoints.calculatePoints(of: objectCounts, afterDays: days)
    }

    mutating func setCount(_ count: Int, of type: SafariObjectType) {
        let others = objectCount - (objectCounts[type] ?? 0)
        objectCounts[type] = min(max(count, 0), SafariAreaSetup.maximumObjects - others)
    }

    mutating func setDays(_ newDays: Int) {
        days = min(max(newDays, 0), SafariObjectPoints.maximumDays)
    }
}

struct SafariZonePlan: Codable, Equatable {
    static let slotCount = 6
    static let starting = SafariZonePlan(layout: [.plains, .meadow, .savannah, .peak, .rockyBeach, .wetland])

    var layout: [SafariArea]
    var setups: [SafariArea: SafariAreaSetup] = [:]
    var timeOfDay = SafariTimeOfDay.day
    var method = SafariEncounterMethod.walking
    var lead = SafariLead()

    init(layout: [SafariArea]) {
        self.layout = layout
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        layout = try values.decode([SafariArea].self, forKey: .layout)
        setups = try values.decodeIfPresent([SafariArea: SafariAreaSetup].self, forKey: .setups) ?? [:]
        timeOfDay = try values.decodeIfPresent(SafariTimeOfDay.self, forKey: .timeOfDay) ?? .day
        method = try values.decodeIfPresent(SafariEncounterMethod.self, forKey: .method) ?? .walking
        lead = try values.decodeIfPresent(SafariLead.self, forKey: .lead) ?? SafariLead()
    }

    func findSetup(of area: SafariArea) -> SafariAreaSetup {
        return setups[area] ?? SafariAreaSetup()
    }

    mutating func updateSetup(of area: SafariArea, _ change: (inout SafariAreaSetup) -> Void) {
        var setup = findSetup(of: area)
        change(&setup)
        setups[area] = setup
    }

    mutating func place(_ area: SafariArea, at slot: Int) {
        guard layout.indices.contains(slot), layout[slot] != area else { return }
        if let existing = layout.firstIndex(of: area) {
            layout.swapAt(existing, slot)
        } else {
            layout[slot] = area
        }
    }

    var isValid: Bool {
        return layout.count == SafariZonePlan.slotCount && Set(layout).count == SafariZonePlan.slotCount
    }
}
