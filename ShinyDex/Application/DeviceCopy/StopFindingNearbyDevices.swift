import Foundation

struct StopFindingNearbyDevicesCommand {}

final class StopFindingNearbyDevicesHandler {
    private let finder: NearbyDeviceFinder

    init(finder: NearbyDeviceFinder) {
        self.finder = finder
    }

    func handle(_ command: StopFindingNearbyDevicesCommand) {
        finder.stopFinding()
    }
}
