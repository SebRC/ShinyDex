import Foundation

final class JSONFileAppliedRoundEventsRepository: AppliedRoundEventsRepository {
    private struct StoredEvent: Codable {
        let id: UUID
        let appliedDate: Date
    }

    private let fileURL: URL
    private var cachedEvents: AppliedRoundEvents?

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    static func makeDefault() -> JSONFileAppliedRoundEventsRepository {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return JSONFileAppliedRoundEventsRepository(fileURL: directory.appendingPathComponent("SaveSyncAppliedRounds.json"))
    }

    func get() -> AppliedRoundEvents {
        if let cachedEvents = cachedEvents { return cachedEvents }
        let storedEvents = (try? Data(contentsOf: fileURL)).flatMap { try? JSONDecoder().decode([StoredEvent].self, from: $0) } ?? []
        let events = AppliedRoundEvents(events: storedEvents.map { AppliedRoundEvent(id: $0.id, appliedDate: $0.appliedDate) })
        cachedEvents = events
        return events
    }

    func save(_ events: AppliedRoundEvents) {
        cachedEvents = events
        let storedEvents = events.events.map { StoredEvent(id: $0.id, appliedDate: $0.appliedDate) }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(storedEvents).write(to: fileURL, options: .atomic)
        }
        catch {
            print("Could not save applied SaveSync rounds. \(error)")
        }
    }
}
