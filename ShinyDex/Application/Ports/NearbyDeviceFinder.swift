import Foundation

struct NearbyDevice: Equatable {
    let id: String
    let name: String
}

enum NearbyDeviceDownloadError: Error {
    case deviceNotFound
    case connectionFailed
}

protocol NearbyDeviceFinder: AnyObject {
    var devices: [NearbyDevice] { get }
    func startFinding(onChange: @escaping () -> Void)
    func stopFinding()
    func downloadData(from deviceId: String, completion: @escaping (Result<Data, Error>) -> Void)
}
