import Foundation

struct EncounterCondition: Equatable {
    enum TimeOfDay: CaseIterable {
        case morning
        case day
        case night
    }

    fileprivate static let timePhrases: [(phrase: String, time: TimeOfDay)] = [
        ("in the morning", .morning),
        ("during the day", .day),
        ("at night", .night)
    ]

    let times: Set<TimeOfDay>
    let situation: String

    init(_ text: String?) {
        var times = Set<TimeOfDay>()
        var situations = [String]()
        for part in (text ?? "").components(separatedBy: ", ") where !part.isEmpty {
            let found = EncounterCondition.findTimes(in: part)
            if let found = found {
                times.formUnion(found)
            } else {
                situations.append(part.lowercased())
            }
        }
        self.times = times.isEmpty ? Set(TimeOfDay.allCases) : times
        situation = situations.joined(separator: ", ")
    }

    func canHappen(alongside other: EncounterCondition) -> Bool {
        return situation == other.situation && !times.isDisjoint(with: other.times)
    }

    fileprivate static func findTimes(in part: String) -> Set<TimeOfDay>? {
        var remainder = part.lowercased()
        var times = Set<TimeOfDay>()
        for entry in timePhrases where remainder.contains(entry.phrase) {
            times.insert(entry.time)
            remainder = remainder.replacingOccurrences(of: entry.phrase, with: "")
        }
        let leftover = remainder.replacingOccurrences(of: " or ", with: " ").trimmingCharacters(in: .whitespaces)
        return times.isEmpty || !leftover.isEmpty ? nil : times
    }
}
