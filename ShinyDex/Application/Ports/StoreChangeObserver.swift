import Foundation

protocol StoreChangeObserver: AnyObject {
    var onChange: (() -> Void)? { get set }
}
