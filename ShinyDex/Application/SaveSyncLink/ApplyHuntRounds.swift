import Foundation

struct ApplyHuntRoundsCommand {
    let events: [HuntRoundEvent]
}

struct AppliedHuntRounds: Equatable {
    static let none = AppliedHuntRounds(handledIds: [], newEventCount: 0, milestones: [])

    let handledIds: [UUID]
    let newEventCount: Int
    let milestones: [ReachedMilestone]

    func merging(_ other: AppliedHuntRounds) -> AppliedHuntRounds {
        return AppliedHuntRounds(handledIds: handledIds + other.handledIds,
                                 newEventCount: newEventCount + other.newEventCount,
                                 milestones: milestones + other.milestones)
    }
}

enum SaveSyncLinkKeys {
    static let lastRoundDate = "saveSyncLinkLastRoundDate"
}

final class ApplyHuntRoundsHandler {
    private let huntRepository: HuntRepository
    private let appliedRoundEventsRepository: AppliedRoundEventsRepository
    private let changeEncounters: ChangeEncountersHandler
    private let keyValueStore: KeyValueStore
    private let makeCurrentDate: () -> Date

    init(huntRepository: HuntRepository, appliedRoundEventsRepository: AppliedRoundEventsRepository, changeEncounters: ChangeEncountersHandler,
         keyValueStore: KeyValueStore, makeCurrentDate: @escaping () -> Date = Date.init) {
        self.huntRepository = huntRepository
        self.appliedRoundEventsRepository = appliedRoundEventsRepository
        self.changeEncounters = changeEncounters
        self.keyValueStore = keyValueStore
        self.makeCurrentDate = makeCurrentDate
    }

    @discardableResult
    func handle(_ command: ApplyHuntRoundsCommand) -> AppliedHuntRounds {
        var appliedEvents = appliedRoundEventsRepository.get()
        let hunts = huntRepository.getAll()
        var newIds = [UUID]()
        var milestones = [ReachedMilestone]()
        for event in command.events where !appliedEvents.contains(event.id) && !newIds.contains(event.id) {
            newIds.append(event.id)
            guard let hunt = hunts.first(where: { $0.id == event.huntId }) else { continue }
            milestones += apply(event, to: hunt)
        }
        if !newIds.isEmpty {
            let now = makeCurrentDate()
            appliedEvents.record(newIds, at: now)
            appliedRoundEventsRepository.save(appliedEvents)
            keyValueStore.set(now, forKey: SaveSyncLinkKeys.lastRoundDate)
        }
        return AppliedHuntRounds(handledIds: command.events.map(\.id), newEventCount: newIds.count, milestones: milestones)
    }

    private func apply(_ event: HuntRoundEvent, to hunt: Hunt) -> [ReachedMilestone] {
        guard event.rounds != 0 else { return [] }
        return hunt.indexes.compactMap { number in
            changeEncounters.handle(ChangeEncountersCommand(number: number, change: .addIncrements(event.rounds)))
        }
    }
}
