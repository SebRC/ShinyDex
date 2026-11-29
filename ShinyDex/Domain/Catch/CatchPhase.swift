import Foundation

struct CatchPhase: Equatable {
    let catchId: UUID
    let foundAt: Int?

    var isCountedInTarget: Bool {
        return foundAt != nil
    }

    static func encode(_ phases: [CatchPhase]) -> String? {
        guard !phases.isEmpty else { return nil }
        return phases.map { phase in phase.foundAt.map { "\(phase.catchId.uuidString):\($0)" } ?? phase.catchId.uuidString }.joined(separator: ",")
    }

    static func decode(_ encoded: String?) -> [CatchPhase] {
        return (encoded ?? "").split(separator: ",").compactMap { part in
            let fields = part.split(separator: ":")
            guard let catchId = fields.first.flatMap({ UUID(uuidString: String($0)) }) else { return nil }
            return CatchPhase(catchId: catchId, foundAt: fields.count == 2 ? Int(fields[1]) : nil)
        }
    }
}
