import Foundation

protocol LinkConnectionStatus: AnyObject {
    var isListening: Bool { get }
    var connectedDeviceCount: Int { get }
}
