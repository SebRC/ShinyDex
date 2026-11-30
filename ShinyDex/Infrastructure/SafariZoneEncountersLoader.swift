import Foundation

enum SafariZoneEncountersLoader {
    private struct File: Decodable {
        let areas: [Area]
        let steel: [Int]
        let electric: [Int]
    }

    private struct Area: Decodable {
        let area: Int
        let hasWater: Bool
        let tables: [String: Table]
    }

    private struct Table: Decodable {
        let slots: [[[Int]]]
        let bonuses: [Bonus]
    }

    private struct Bonus: Decodable {
        let conditions: [[Int]]
        let encounters: [[Int]]
    }

    static func load(from resourceLoader: ResourceLoader) -> SafariZoneEncounters {
        guard let data = resourceLoader.loadData(ofResource: "safariZone", withExtension: "json"),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            return SafariZoneEncounters(areas: [:])
        }
        return SafariZoneEncounters(areas: Dictionary(file.areas.compactMap(makeArea).map { ($0.area, $0) }, uniquingKeysWith: { first, _ in first }),
                                    steel: Set(file.steel), electric: Set(file.electric))
    }

    private static func makeArea(_ area: Area) -> SafariAreaEncounters? {
        guard let safariArea = SafariArea(rawValue: area.area) else { return nil }
        let tables = area.tables.reduce(into: [SafariEncounterMethod: SafariEncounterTable]()) { tables, entry in
            guard let method = SafariEncounterMethod(rawValue: entry.key) else { return }
            tables[method] = SafariEncounterTable(slotsByTime: entry.value.slots.map { $0.compactMap(makeEncounter) },
                                                  bonuses: entry.value.bonuses.map(makeBonus))
        }
        return SafariAreaEncounters(area: safariArea, hasWater: area.hasWater, tables: tables)
    }

    private static func makeBonus(_ bonus: Bonus) -> SafariBonusEncounter {
        let conditions = bonus.conditions.compactMap { pair -> SafariUnlockCondition? in
            guard pair.count == 2, let type = SafariObjectType(rawValue: pair[0]) else { return nil }
            return SafariUnlockCondition(type: type, points: pair[1])
        }
        return SafariBonusEncounter(conditions: conditions, encountersByTime: bonus.encounters.compactMap(makeEncounter))
    }

    private static func makeEncounter(_ pair: [Int]) -> SafariEncounter? {
        guard pair.count == 2 else { return nil }
        return SafariEncounter(number: pair[0], level: pair[1])
    }
}
