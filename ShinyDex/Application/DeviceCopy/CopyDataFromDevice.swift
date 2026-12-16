import Foundation

struct CopyDataFromDeviceCommand {
    let deviceName: String
    let data: Data
}

final class CopyDataFromDeviceHandler {
    private let restoreBackup: RestoreBackupHandler
    private let keyValueStore: KeyValueStore
    private let makeCurrentDate: () -> Date

    init(restoreBackup: RestoreBackupHandler, keyValueStore: KeyValueStore, makeCurrentDate: @escaping () -> Date = Date.init) {
        self.restoreBackup = restoreBackup
        self.keyValueStore = keyValueStore
        self.makeCurrentDate = makeCurrentDate
    }

    func handle(_ command: CopyDataFromDeviceCommand) throws {
        try restoreBackup.handle(RestoreBackupCommand(data: command.data))
        keyValueStore.setString(command.deviceName, forKey: DeviceCopyKeys.lastCopyDeviceName)
        keyValueStore.set(makeCurrentDate(), forKey: DeviceCopyKeys.lastCopyDate)
    }
}
