import Foundation

struct CatchPlacement: Equatable {
    enum Kind: String {
        case caught
        case moved
    }

    let id: UUID
    let catchId: UUID
    let saveFileId: UUID
    let kind: Kind
    let date: Date

    init(id: UUID = UUID(), catchId: UUID, saveFileId: UUID, kind: Kind, date: Date = Date()) {
        self.id = id
        self.catchId = catchId
        self.saveFileId = saveFileId
        self.kind = kind
        self.date = date
    }
}

struct PlacementLog {
    fileprivate let historyByCatch: [UUID: [CatchPlacement]]

    init(placements: [CatchPlacement], saveFileIds: Set<UUID>) {
        let known = placements.filter { saveFileIds.contains($0.saveFileId) }
        historyByCatch = Dictionary(grouping: known, by: { $0.catchId }).mapValues { history in
            history.sorted { ($0.kind == .caught ? 0 : 1, $0.date) < ($1.kind == .caught ? 0 : 1, $1.date) }
        }
    }

    func findHistory(of catchId: UUID) -> [CatchPlacement] {
        return historyByCatch[catchId] ?? []
    }

    func findOrigin(of catchId: UUID) -> UUID? {
        return findHistory(of: catchId).first { $0.kind == .caught }?.saveFileId
    }

    func findHome(of catchId: UUID) -> UUID? {
        return findHistory(of: catchId).last?.saveFileId
    }

    func findCatchIds(caughtOn saveFileId: UUID) -> Set<UUID> {
        return Set(historyByCatch.keys.filter { findOrigin(of: $0) == saveFileId })
    }

    func findCatchIds(livingIn saveFileId: UUID) -> Set<UUID> {
        return Set(historyByCatch.keys.filter { findHome(of: $0) == saveFileId })
    }
}
