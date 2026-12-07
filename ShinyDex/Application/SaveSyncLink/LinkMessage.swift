import Foundation

enum SaveSyncLink {
    static let protocolVersion = 1
    static let appName = "ShinyDex"
    static let bonjourType = "_shinydex-link._tcp"
    static let folderName = "SaveSync Link"
    static let huntsFileName = "hunts.json"
    static let reportedAppliedIdCount = 500

    static func isRoundsFileName(_ fileName: String) -> Bool {
        return fileName.hasPrefix("rounds-") && fileName.hasSuffix(".json")
    }
}

enum LinkMessage: Equatable {
    case hello(app: String, protocolVersion: Int)
    case getHunts
    case rounds([HuntRoundEvent])
    case hunts(LinkHuntsSnapshot)
    case ack([UUID])
    case unknown(String)

    private struct Wire: Codable {
        var type: String
        var app: String?
        var `protocol`: Int?
        var events: [HuntRoundEvent]?
        var hunts: [LinkHunt]?
        var appliedIds: [UUID]?
        var ids: [UUID]?
    }

    func encodeLine() throws -> Data {
        var line = try LinkCoding.makeEncoder().encode(makeWire())
        line.append(LineBuffer.newline)
        return line
    }

    static func decode(line: Data) throws -> LinkMessage {
        let wire = try LinkCoding.makeDecoder().decode(Wire.self, from: line)
        switch wire.type {
        case "hello": return .hello(app: wire.app ?? "", protocolVersion: wire.protocol ?? 0)
        case "getHunts": return .getHunts
        case "rounds": return .rounds(wire.events ?? [])
        case "hunts": return .hunts(LinkHuntsSnapshot(hunts: wire.hunts ?? [], appliedIds: wire.appliedIds ?? []))
        case "ack": return .ack(wire.ids ?? [])
        default: return .unknown(wire.type)
        }
    }

    private func makeWire() -> Wire {
        switch self {
        case .hello(let app, let protocolVersion): return Wire(type: "hello", app: app, protocol: protocolVersion)
        case .getHunts: return Wire(type: "getHunts")
        case .rounds(let events): return Wire(type: "rounds", events: events)
        case .hunts(let snapshot): return Wire(type: "hunts", hunts: snapshot.hunts, appliedIds: snapshot.appliedIds)
        case .ack(let ids): return Wire(type: "ack", ids: ids)
        case .unknown(let type): return Wire(type: type)
        }
    }
}

struct LinkRoundsFile: Codable, Equatable {
    let `protocol`: Int
    let events: [HuntRoundEvent]
}

struct LineBuffer {
    static let newline = UInt8(ascii: "\n")

    private var pending = Data()

    mutating func append(_ data: Data) -> [Data] {
        pending.append(data)
        var lines = [Data]()
        while let newlineIndex = pending.firstIndex(of: LineBuffer.newline) {
            let line = pending[pending.startIndex..<newlineIndex]
            if !line.isEmpty {
                lines.append(Data(line))
            }
            pending.removeSubrange(pending.startIndex...newlineIndex)
        }
        return lines
    }
}

enum LinkCoding {
    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            guard let date = parseDate(text) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not an ISO 8601 date: \(text)"))
            }
            return date
        }
        return decoder
    }

    static func parseDate(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }
}
