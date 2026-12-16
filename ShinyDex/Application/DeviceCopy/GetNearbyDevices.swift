import Foundation

struct GetNearbyDevicesQuery {}

final class GetNearbyDevicesHandler {
    private let finder: NearbyDeviceFinder

    init(finder: NearbyDeviceFinder) {
        self.finder = finder
    }

    func handle(_ query: GetNearbyDevicesQuery) -> [NearbyDevice] {
        return finder.devices.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
