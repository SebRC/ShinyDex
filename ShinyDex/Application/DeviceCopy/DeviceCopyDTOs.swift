import Foundation

struct DeviceCopyPreview {
    let deviceName: String
    let data: Data
    let summary: BackupSummary
    let lostCatchCount: Int
    let lostEncounterCount: Int

    var losesData: Bool {
        return lostCatchCount > 0 || lostEncounterCount > 0
    }
}

struct DeviceCopyStatus: Equatable {
    let lastCopyDeviceName: String?
    let lastCopyDate: Date?
}

enum DeviceCopyKeys {
    static let lastCopyDeviceName = "deviceCopyLastDeviceName"
    static let lastCopyDate = "deviceCopyLastDate"
}
