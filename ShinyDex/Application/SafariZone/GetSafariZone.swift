import Foundation

struct GetSafariZoneQuery {}

final class GetSafariZoneHandler {
    private let keyValueStore: KeyValueStore
    private let pokemonRepository: PokemonRepository
    private let encounters: SafariZoneEncounters

    init(keyValueStore: KeyValueStore, pokemonRepository: PokemonRepository, encounters: SafariZoneEncounters) {
        self.keyValueStore = keyValueStore
        self.pokemonRepository = pokemonRepository
        self.encounters = encounters
    }

    func handle(_ query: GetSafariZoneQuery) -> SafariZoneOverview {
        let plan = SafariZonePlanStorage(keyValueStore: keyValueStore).loadPlan()
        let mapper = SafariEncounterRowMapper(namesByNumber: Dictionary(pokemonRepository.getAll().map { ($0.number, $0.name) }, uniquingKeysWith: { first, _ in first }),
                                              encounters: encounters)
        let slots = plan.layout.enumerated().map { slot, area -> SafariSlotSummary in
            let setup = plan.findSetup(of: area)
            let hasWater = encounters.hasWater(in: area)
            let found = plan.method.needsWater && !hasWater ? [] : encounters.findSlots(in: area, method: plan.method, time: plan.timeOfDay, points: setup.points)
            let report = mapper.makeReport(of: found, method: plan.method, lead: plan.lead)
            return SafariSlotSummary(slot: slot, area: area, objectCounts: setup.objectCounts, days: setup.days, hasWater: hasWater, encounters: report.rows,
                                     relativeSpeed: report.relativeSpeed)
        }
        return SafariZoneOverview(slots: slots, timeOfDay: plan.timeOfDay, method: plan.method, lead: plan.lead)
    }
}

struct GetSafariAreaQuery {
    let slot: Int
}

final class GetSafariAreaHandler {
    private let keyValueStore: KeyValueStore
    private let pokemonRepository: PokemonRepository
    private let encounters: SafariZoneEncounters

    init(keyValueStore: KeyValueStore, pokemonRepository: PokemonRepository, encounters: SafariZoneEncounters) {
        self.keyValueStore = keyValueStore
        self.pokemonRepository = pokemonRepository
        self.encounters = encounters
    }

    func handle(_ query: GetSafariAreaQuery) -> SafariAreaDetails? {
        let plan = SafariZonePlanStorage(keyValueStore: keyValueStore).loadPlan()
        guard plan.layout.indices.contains(query.slot) else { return nil }
        let area = plan.layout[query.slot]
        let setup = plan.findSetup(of: area)
        let points = setup.points
        let namesByNumber = Dictionary(pokemonRepository.getAll().map { ($0.number, $0.name) }, uniquingKeysWith: { first, _ in first })
        let hasWater = encounters.hasWater(in: area)
        let isAvailable = !plan.method.needsWater || hasWater
        let found = isAvailable ? encounters.findSlots(in: area, method: plan.method, time: plan.timeOfDay, points: points) : []
        let locked = isAvailable ? encounters.findLockedBonuses(in: area, method: plan.method, points: points).compactMap { bonus -> SafariLockedBonus? in
            guard let encounter = bonus.findEncounter(at: plan.timeOfDay) else { return nil }
            let requirements = bonus.conditions.map { condition in
                SafariRequirement(type: condition.type, points: condition.points, currentPoints: points[condition.type] ?? 0,
                                  objectsNeeded: SafariObjectPoints.findObjectsNeeded(for: condition.points, of: condition.type, afterDays: setup.days),
                                  currentObjects: setup.objectCounts[condition.type] ?? 0)
            }
            return SafariLockedBonus(number: encounter.number, name: namesByNumber[encounter.number] ?? "#\(encounter.number + 1)", level: encounter.level, requirements: requirements)
        } : []
        let types = SafariObjectType.allCases
        let mapper = SafariEncounterRowMapper(namesByNumber: namesByNumber, encounters: encounters)
        let report = mapper.makeReport(of: found, method: plan.method, lead: plan.lead)
        return SafariAreaDetails(slot: query.slot, area: area, objectCounts: setup.objectCounts, objectCount: setup.objectCount, maximumObjects: SafariAreaSetup.maximumObjects,
                                 days: setup.days, maximumDays: SafariObjectPoints.maximumDays, points: points,
                                 pointsPerObject: Dictionary(uniqueKeysWithValues: types.map { ($0, SafariObjectPoints.findPointsPerObject(of: $0, afterDays: setup.days)) }),
                                 daysUntilNextPoint: types.reduce(into: [:]) { result, type in
                                     result[type] = SafariObjectPoints.findDaysUntilNextPoint(of: type, afterDays: setup.days)
                                 },
                                 hasWater: hasWater, timeOfDay: plan.timeOfDay, method: plan.method, lead: plan.lead, relativeSpeed: report.relativeSpeed,
                                 encounters: report.rows, lockedBonuses: locked,
                                 repelOptions: SafariRepelOptionFinder(mapper: mapper).findOptions(for: found, method: plan.method, lead: plan.lead))
    }
}
