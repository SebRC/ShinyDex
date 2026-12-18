import Foundation

struct HuntID: Hashable {
    let rawValue: UUID
}

struct CatchID: Hashable {
    let rawValue: UUID
}

struct JourneyID: Hashable {
    let rawValue: UUID
}

struct JourneyEntryID: Hashable {
    let rawValue: UUID
}

struct BingoBoardID: Hashable {
    let rawValue: UUID
}

struct TeamID: Hashable {
    let rawValue: UUID
}

struct SaveFileID: Hashable {
    let rawValue: UUID
}

struct MilestoneID: Hashable {
    let rawValue: String
}

struct UnownChallengeID: Hashable {
    let rawValue: UUID
}

struct PhotoID: Hashable {
    let rawValue: UUID
}
