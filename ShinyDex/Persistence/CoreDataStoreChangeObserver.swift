import CoreData

final class CoreDataStoreChangeObserver: StoreChangeObserver {
    var onChange: (() -> Void)?

    private var observation: NSObjectProtocol?

    init(context: NSManagedObjectContext) {
        observation = NotificationCenter.default.addObserver(forName: NSManagedObjectContext.didChangeObjectsNotification, object: context, queue: .main) { [weak self] _ in
            self?.onChange?()
        }
    }

    deinit {
        observation.map(NotificationCenter.default.removeObserver)
    }
}
