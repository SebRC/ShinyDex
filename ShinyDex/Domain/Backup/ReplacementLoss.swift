import Foundation

struct ReplacementLoss: Equatable {
    let catchCount: Int
    let encounterCount: Int

    var isEmpty: Bool {
        return catchCount == 0 && encounterCount == 0
    }

    static func calculate(currentCatchIds: Set<UUID>, incomingCatchIds: Set<UUID>,
                          currentEncountersByNumber: [Int: Int], incomingEncountersByNumber: [Int: Int]) -> ReplacementLoss {
        let missingEncounters = currentEncountersByNumber.reduce(0) { total, entry in
            let incoming = incomingEncountersByNumber[entry.key] ?? 0
            return total + max(0, entry.value - incoming)
        }
        return ReplacementLoss(catchCount: currentCatchIds.subtracting(incomingCatchIds).count, encounterCount: missingEncounters)
    }
}
