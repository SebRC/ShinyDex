import Foundation

struct AppliedRoundEvent: Equatable {
    let id: UUID
    let appliedDate: Date
}

struct AppliedRoundEvents: Equatable {
    static let keptDuration: TimeInterval = 30 * 24 * 60 * 60
    static let keptCount = 5000

    private(set) var events: [AppliedRoundEvent]

    init(events: [AppliedRoundEvent] = []) {
        self.events = events
    }

    func contains(_ id: UUID) -> Bool {
        return events.contains { $0.id == id }
    }

    mutating func record(_ ids: [UUID], at date: Date) {
        events.append(contentsOf: ids.map { AppliedRoundEvent(id: $0, appliedDate: date) })
        removeExpired(now: date)
    }

    func findMostRecentIds(limit: Int) -> [UUID] {
        return events.suffix(limit).map(\.id)
    }

    private mutating func removeExpired(now: Date) {
        let oldestKeptDate = now.addingTimeInterval(-AppliedRoundEvents.keptDuration)
        let firstKeptByCount = max(events.count - AppliedRoundEvents.keptCount, 0)
        events = events.enumerated()
            .filter { index, event in index >= firstKeptByCount || event.appliedDate >= oldestKeptDate }
            .map(\.element)
    }
}
