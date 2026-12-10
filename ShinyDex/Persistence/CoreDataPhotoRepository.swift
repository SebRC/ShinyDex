import CoreData

final class CoreDataPhotoRepository: PhotoRepository {
    private struct StoredArrangement: Codable {
        let player: StoredTile?
        let members: [StoredMember]
    }

    private struct StoredTile: Codable {
        let column: Int
        let row: Int
    }

    private struct StoredMember: Codable {
        let catchId: UUID
        let column: Int
        let row: Int
    }

    private let managedContext: NSManagedObjectContext
    private let entity: NSEntityDescription

    init(managedContext: NSManagedObjectContext) {
        self.managedContext = managedContext
        entity = NSEntityDescription.entity(forEntityName: "PhotoEntity", in: managedContext)!
    }

    func getAll() -> [Photo] {
        return fetch(predicate: nil).compactMap { photoEntity in
            guard let id = photoEntity.value(forKey: "id") as? UUID else { return nil }
            let arrangement = (photoEntity.value(forKey: "arrangement") as? String)
                .flatMap { $0.data(using: .utf8) }
                .flatMap { try? JSONDecoder().decode(StoredArrangement.self, from: $0) }
            return Photo(id: id,
                         spotId: photoEntity.value(forKey: "spotId") as? Int ?? 0,
                         takenDate: photoEntity.value(forKey: "takenDate") as? Date ?? Date(timeIntervalSince1970: 0),
                         playerTile: arrangement?.player.map { PhotoTile(column: $0.column, row: $0.row) },
                         members: arrangement?.members.map { PhotoMember(catchId: $0.catchId, tile: PhotoTile(column: $0.column, row: $0.row)) } ?? [])
        }
    }

    func save(_ photo: Photo) {
        let photoEntity = fetch(predicate: makeIdPredicate(photo.id)).first ?? NSManagedObject(entity: entity, insertInto: managedContext)
        let arrangement = StoredArrangement(player: photo.playerTile.map { StoredTile(column: $0.column, row: $0.row) },
                                            members: photo.members.map { StoredMember(catchId: $0.catchId, column: $0.tile.column, row: $0.tile.row) })
        photoEntity.setValue(photo.id, forKey: "id")
        photoEntity.setValue(photo.spotId, forKey: "spotId")
        photoEntity.setValue(photo.takenDate, forKey: "takenDate")
        photoEntity.setValue((try? JSONEncoder().encode(arrangement)).flatMap { String(data: $0, encoding: .utf8) }, forKey: "arrangement")
        saveContext()
    }

    func delete(id: UUID) {
        fetch(predicate: makeIdPredicate(id)).forEach(managedContext.delete)
        saveContext()
    }

    private func makeIdPredicate(_ id: UUID) -> NSPredicate {
        return NSPredicate(format: "id == %@", id as CVarArg)
    }

    private func saveContext() {
        guard managedContext.hasChanges else { return }
        do {
            try managedContext.save()
        }
        catch let error as NSError {
            print("Could not save photos. \(error.localizedDescription)")
        }
    }

    private func fetch(predicate: NSPredicate?) -> [NSManagedObject] {
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: "PhotoEntity")
        fetchRequest.predicate = predicate
        do {
            return try managedContext.fetch(fetchRequest)
        }
        catch let error as NSError {
            print("Could not fetch PhotoEntity table. \(error.localizedDescription)")
        }
        return []
    }
}
