import Foundation

struct GetSaveSyncLinkStatusQuery {}

struct SaveSyncLinkStatus: Equatable {
    let isListening: Bool
    let connectedDeviceCount: Int
    let sharedFolderName: String?
    let lastRoundDate: Date?
}

final class GetSaveSyncLinkStatusHandler {
    private let connectionStatus: LinkConnectionStatus
    private let backupFolder: BackupFolder
    private let keyValueStore: KeyValueStore

    init(connectionStatus: LinkConnectionStatus, backupFolder: BackupFolder, keyValueStore: KeyValueStore) {
        self.connectionStatus = connectionStatus
        self.backupFolder = backupFolder
        self.keyValueStore = keyValueStore
    }

    func handle(_ query: GetSaveSyncLinkStatusQuery) -> SaveSyncLinkStatus {
        return SaveSyncLinkStatus(isListening: connectionStatus.isListening,
                                  connectedDeviceCount: connectionStatus.connectedDeviceCount,
                                  sharedFolderName: backupFolder.name,
                                  lastRoundDate: keyValueStore.getDate(forKey: SaveSyncLinkKeys.lastRoundDate))
    }
}
