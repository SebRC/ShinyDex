import Foundation

struct StartFindingNearbyDevicesCommand {
    let onChange: () -> Void
}

final class StartFindingNearbyDevicesHandler {
    private let finder: NearbyDeviceFinder

    init(finder: NearbyDeviceFinder) {
        self.finder = finder
    }

    func handle(_ command: StartFindingNearbyDevicesCommand) {
        finder.startFinding(onChange: command.onChange)
    }
}
