import Foundation

struct UpdateSafariZoneCommand {
    enum Change {
        case place(SafariArea, slot: Int)
        case objectCount(Int, type: SafariObjectType, slot: Int)
        case days(Int, slot: Int)
        case timeOfDay(SafariTimeOfDay)
        case method(SafariEncounterMethod)
        case leadLevel(Int)
        case leadAbility(SafariLeadAbility)
        case repel(Bool)
        case repelTrick(level: Int)
        case reset
    }

    let change: Change
}

final class UpdateSafariZoneHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: UpdateSafariZoneCommand) {
        let storage = SafariZonePlanStorage(keyValueStore: keyValueStore)
        var plan = storage.loadPlan()
        switch command.change {
        case .place(let area, let slot):
            plan.place(area, at: slot)
        case .objectCount(let count, let type, let slot):
            guard plan.layout.indices.contains(slot) else { return }
            plan.updateSetup(of: plan.layout[slot]) { $0.setCount(count, of: type) }
        case .days(let days, let slot):
            guard plan.layout.indices.contains(slot) else { return }
            plan.updateSetup(of: plan.layout[slot]) { $0.setDays(days) }
        case .timeOfDay(let time):
            plan.timeOfDay = time
        case .method(let method):
            plan.method = method
        case .leadLevel(let level):
            plan.lead.setLevel(level)
        case .leadAbility(let ability):
            plan.lead.ability = ability
        case .repel(let usesRepel):
            plan.lead.usesRepel = usesRepel
        case .repelTrick(let level):
            plan.lead.setLevel(level)
            plan.lead.usesRepel = true
        case .reset:
            plan = SafariZonePlan.starting
        }
        storage.savePlan(plan)
    }
}
