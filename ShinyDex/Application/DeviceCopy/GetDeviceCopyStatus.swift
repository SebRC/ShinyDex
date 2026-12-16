import Foundation

struct GetDeviceCopyStatusQuery {}

final class GetDeviceCopyStatusHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ query: GetDeviceCopyStatusQuery) -> DeviceCopyStatus {
        return DeviceCopyStatus(lastCopyDeviceName: keyValueStore.getString(forKey: DeviceCopyKeys.lastCopyDeviceName),
                                lastCopyDate: keyValueStore.getDate(forKey: DeviceCopyKeys.lastCopyDate))
    }
}
