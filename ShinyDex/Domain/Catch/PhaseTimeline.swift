import Foundation

struct PhaseTimeline: Equatable {
    struct Find: Equatable {
        let catchId: UUID
        let foundAt: Int
    }

    let finds: [Find]
    let totalEncounters: Int

    init(targetEncounters: Int, phases: [CatchPhase], encountersByPhase: [UUID: Int]) {
        let separateHunts = phases.filter { !$0.isCountedInTarget }
        let countedInTarget = phases.filter { $0.isCountedInTarget }
        var separateCursor = 0
        let separateFinds = separateHunts.map { phase -> Find in
            separateCursor += encountersByPhase[phase.catchId] ?? 0
            return Find(catchId: phase.catchId, foundAt: separateCursor)
        }
        let latestMark = countedInTarget.compactMap { $0.foundAt }.max() ?? 0
        let isTargetCountedFromLatestPhase = latestMark > targetEncounters
        let huntEncounters = isTargetCountedFromLatestPhase ? latestMark + targetEncounters : targetEncounters
        let huntFinds = countedInTarget.compactMap { phase in
            phase.foundAt.map { Find(catchId: phase.catchId, foundAt: separateCursor + $0) }
        }
        finds = (separateFinds + huntFinds).enumerated()
            .sorted { $0.element.foundAt == $1.element.foundAt ? $0.offset < $1.offset : $0.element.foundAt < $1.element.foundAt }
            .map { $0.element }
        totalEncounters = separateCursor + huntEncounters
    }

    func findMark(of catchId: UUID) -> Int? {
        return finds.first { $0.catchId == catchId }?.foundAt
    }
}
