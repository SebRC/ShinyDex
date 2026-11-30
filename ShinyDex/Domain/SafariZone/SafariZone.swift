import Foundation

enum SafariArea: Int, CaseIterable, Codable {
    case plains
    case meadow
    case savannah
    case peak
    case rockyBeach
    case wetland
    case forest
    case swamp
    case marshland
    case wasteland
    case mountain
    case desert
}

enum SafariObjectType: Int, CaseIterable, Codable {
    case plains = 1
    case forest
    case peak
    case water
}

enum SafariObject: CaseIterable {
    case shrubbery
    case redFlower
    case whiteFlower
    case tree
    case stump
    case branches
    case smallRock
    case bigRock
    case mossyRock
    case puddle
    case fountain
    case waterHole

    var type: SafariObjectType {
        switch self {
        case .shrubbery, .redFlower, .whiteFlower: return .plains
        case .tree, .stump, .branches: return .forest
        case .smallRock, .bigRock, .mossyRock: return .peak
        case .puddle, .fountain, .waterHole: return .water
        }
    }

    var tileSide: Int {
        switch self {
        case .shrubbery, .redFlower, .whiteFlower, .smallRock: return 1
        default: return 2
        }
    }
}

extension SafariObjectType {
    var objects: [SafariObject] {
        return SafariObject.allCases.filter { $0.type == self }
    }
}

enum SafariTimeOfDay: Int, CaseIterable, Codable {
    case morning
    case day
    case night
}

enum SafariEncounterMethod: String, CaseIterable, Codable {
    case walking
    case surfing
    case oldRod
    case goodRod
    case superRod

    var needsWater: Bool {
        return self != .walking
    }
}

struct SafariEncounter: Equatable {
    let number: Int
    let level: Int
}

struct SafariSlot: Equatable {
    let encounter: SafariEncounter
    let isBonus: Bool
}

struct SafariUnlockCondition: Equatable {
    let type: SafariObjectType
    let points: Int
}

struct SafariBonusEncounter: Equatable {
    let conditions: [SafariUnlockCondition]
    let encountersByTime: [SafariEncounter]

    func findEncounter(at time: SafariTimeOfDay) -> SafariEncounter? {
        return encountersByTime.indices.contains(time.rawValue) ? encountersByTime[time.rawValue] : nil
    }

    func isUnlocked(by points: [SafariObjectType: Int]) -> Bool {
        return conditions.allSatisfy { (points[$0.type] ?? 0) >= $0.points }
    }
}

struct SafariEncounterTable: Equatable {
    let slotsByTime: [[SafariEncounter]]
    let bonuses: [SafariBonusEncounter]

    func findSlots(at time: SafariTimeOfDay) -> [SafariEncounter] {
        return slotsByTime.indices.contains(time.rawValue) ? slotsByTime[time.rawValue] : []
    }
}

struct SafariAreaEncounters: Equatable {
    let area: SafariArea
    let hasWater: Bool
    let tables: [SafariEncounterMethod: SafariEncounterTable]
}

struct SafariZoneEncounters {
    static let slotCount = 10

    let areas: [SafariArea: SafariAreaEncounters]
    var steel: Set<Int> = []
    var electric: Set<Int> = []

    func findSlots(in area: SafariArea, method: SafariEncounterMethod, time: SafariTimeOfDay, points: [SafariObjectType: Int]) -> [SafariSlot] {
        guard let table = areas[area]?.tables[method] else { return [] }
        var slots = table.findSlots(at: time).map { SafariSlot(encounter: $0, isBonus: false) }
        let unlocked = table.bonuses.filter { $0.isUnlocked(by: points) }.compactMap { $0.findEncounter(at: time) }
        for (index, encounter) in unlocked.prefix(SafariZoneEncounters.slotCount).enumerated() where slots.indices.contains(index) {
            slots[index] = SafariSlot(encounter: encounter, isBonus: true)
        }
        return slots
    }

    func findLockedBonuses(in area: SafariArea, method: SafariEncounterMethod, points: [SafariObjectType: Int]) -> [SafariBonusEncounter] {
        return areas[area]?.tables[method]?.bonuses.filter { !$0.isUnlocked(by: points) } ?? []
    }

    func hasWater(in area: SafariArea) -> Bool {
        return areas[area]?.hasWater ?? false
    }
}

enum SafariObjectPoints {
    static let maximumDays = 255
    static let maximumPoints = 7
    fileprivate static let levelThresholds: [SafariObjectType: [Int]] = [
        .plains: [1, 5, 10, 15, 20],
        .forest: [2, 6, 11, 16, 21],
        .peak: [3, 7, 12, 17, 22],
        .water: [4, 8, 13, 18, 23]
    ]
    fileprivate static let lastThreshold = 25
    fileprivate static let daysPerLevel = 10

    static func findPointsPerObject(of type: SafariObjectType, afterDays days: Int) -> Int {
        let level = min(max(days, 0), maximumDays) / daysPerLevel
        let thresholds = levelThresholds[type] ?? []
        if let index = thresholds.firstIndex(where: { level < $0 }) {
            return index + 1
        }
        return level < lastThreshold ? maximumPoints - 1 : maximumPoints
    }

    static func findDaysUntilNextPoint(of type: SafariObjectType, afterDays days: Int) -> Int? {
        let current = findPointsPerObject(of: type, afterDays: days)
        guard current < maximumPoints else { return nil }
        return (days...maximumDays).first { findPointsPerObject(of: type, afterDays: $0) > current }.map { $0 - days }
    }

    static func calculatePoints(of counts: [SafariObjectType: Int], afterDays days: Int) -> [SafariObjectType: Int] {
        return Dictionary(uniqueKeysWithValues: SafariObjectType.allCases.map { type in
            (type, (counts[type] ?? 0) * findPointsPerObject(of: type, afterDays: days))
        })
    }

    static func findWorthChanges(of type: SafariObjectType) -> [(days: Int, pointsPerObject: Int)] {
        return (1...maximumDays).compactMap { days in
            let worth = findPointsPerObject(of: type, afterDays: days)
            return worth > findPointsPerObject(of: type, afterDays: days - 1) ? (days, worth) : nil
        }
    }

    static func findObjectsNeeded(for points: Int, of type: SafariObjectType, afterDays days: Int) -> Int {
        let perObject = findPointsPerObject(of: type, afterDays: days)
        return (points + perObject - 1) / perObject
    }
}
