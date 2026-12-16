import CoreData

final class CoreDataSaveFileRepository: SaveFileRepository {
    private let store: CoreDataEntityStore

    init(managedContext: NSManagedObjectContext) {
        store = CoreDataEntityStore(managedContext: managedContext, entityName: "SaveFileEntity")
    }

    func getAll() -> [SaveFile] {
        return store.fetch(predicate: nil).compactMap { entity in
            guard let id = entity.value(forKey: "id") as? UUID,
                  let game = (entity.value(forKey: "game") as? String).flatMap(Games.init(rawValue:)) else { return nil }
            return SaveFile(id: id,
                            game: game,
                            label: entity.value(forKey: "label") as? String,
                            trainerName: entity.value(forKey: "trainerName") as? String,
                            trainerId: (entity.value(forKey: "trainerId") as? NSNumber)?.intValue,
                            language: (entity.value(forKey: "language") as? String).flatMap(GameLanguage.init(rawValue:)),
                            trainerGender: (entity.value(forKey: "trainerGender") as? String).flatMap(TrainerGender.init(rawValue:)),
                            journeyIds: SaveFile.decodeJourneyIds(entity.value(forKey: "journeyIds") as? String),
                            isFavourite: entity.value(forKey: "isFavourite") as? Bool ?? false,
                            completedMilestones: SaveFile.decodeCompletedMilestones(entity.value(forKey: "completedMilestones") as? String),
                            undatedMilestoneIds: SaveFile.decodeUndatedMilestoneIds(entity.value(forKey: "completedMilestones") as? String),
                            ground: (entity.value(forKey: "ground") as? String).flatMap(LivesHereGround.init(rawValue:)) ?? .plains,
                            weather: (entity.value(forKey: "weather") as? String).flatMap(LivesHereWeather.init(rawValue:)) ?? .auto,
                            timeOfDay: (entity.value(forKey: "timeOfDay") as? String).flatMap(LivesHereTimeOfDay.init(rawValue:)) ?? .auto,
                            createdDate: entity.value(forKey: "createdDate") as? Date ?? Date(timeIntervalSince1970: 0))
        }
        .sorted { $0.createdDate < $1.createdDate }
    }

    func save(_ saveFile: SaveFile) {
        let entity = store.findOrInsert(id: saveFile.id)
        entity.setValue(saveFile.id, forKey: "id")
        entity.setValue(saveFile.game.rawValue, forKey: "game")
        entity.setValue(saveFile.label, forKey: "label")
        entity.setValue(saveFile.trainerName, forKey: "trainerName")
        entity.setValue(saveFile.trainerId.map { NSNumber(value: $0) }, forKey: "trainerId")
        entity.setValue(saveFile.language?.rawValue, forKey: "language")
        entity.setValue(saveFile.trainerGender?.rawValue, forKey: "trainerGender")
        entity.setValue(SaveFile.encodeJourneyIds(saveFile.journeyIds), forKey: "journeyIds")
        entity.setValue(saveFile.isFavourite, forKey: "isFavourite")
        entity.setValue(SaveFile.encodeCompletedMilestones(saveFile.completedMilestones, undatedIds: saveFile.undatedMilestoneIds), forKey: "completedMilestones")
        entity.setValue(saveFile.ground.rawValue, forKey: "ground")
        entity.setValue(saveFile.weather.rawValue, forKey: "weather")
        entity.setValue(saveFile.timeOfDay.rawValue, forKey: "timeOfDay")
        entity.setValue(saveFile.createdDate, forKey: "createdDate")
        store.saveContext()
    }

    func delete(id: UUID) {
        store.delete(id: id)
    }
}

final class CoreDataCatchPlacementRepository: CatchPlacementRepository {
    private let store: CoreDataEntityStore

    init(managedContext: NSManagedObjectContext) {
        store = CoreDataEntityStore(managedContext: managedContext, entityName: "CatchPlacementEntity")
    }

    func getAll() -> [CatchPlacement] {
        return store.fetch(predicate: nil).compactMap { entity in
            guard let id = entity.value(forKey: "id") as? UUID,
                  let catchId = entity.value(forKey: "catchId") as? UUID,
                  let saveFileId = entity.value(forKey: "saveFileId") as? UUID,
                  let kind = (entity.value(forKey: "kind") as? String).flatMap(CatchPlacement.Kind.init(rawValue:)) else { return nil }
            return CatchPlacement(id: id, catchId: catchId, saveFileId: saveFileId, kind: kind,
                                  date: entity.value(forKey: "date") as? Date ?? Date(timeIntervalSince1970: 0))
        }
    }

    func save(_ placement: CatchPlacement) {
        let entity = store.findOrInsert(id: placement.id)
        entity.setValue(placement.id, forKey: "id")
        entity.setValue(placement.catchId, forKey: "catchId")
        entity.setValue(placement.saveFileId, forKey: "saveFileId")
        entity.setValue(placement.kind.rawValue, forKey: "kind")
        entity.setValue(placement.date, forKey: "date")
        store.saveContext()
    }

    func delete(id: UUID) {
        store.delete(id: id)
    }
}

final class CoreDataEntityStore {
    private let managedContext: NSManagedObjectContext
    private let entityName: String

    init(managedContext: NSManagedObjectContext, entityName: String) {
        self.managedContext = managedContext
        self.entityName = entityName
    }

    func findOrInsert(id: UUID) -> NSManagedObject {
        return fetch(predicate: makeIdPredicate(id)).first
            ?? NSManagedObject(entity: NSEntityDescription.entity(forEntityName: entityName, in: managedContext)!, insertInto: managedContext)
    }

    func delete(id: UUID) {
        fetch(predicate: makeIdPredicate(id)).forEach(managedContext.delete)
        saveContext()
    }

    func saveContext() {
        guard managedContext.hasChanges else { return }
        do {
            try managedContext.save()
        }
        catch let error as NSError {
            print("Could not save \(entityName). \(error.localizedDescription)")
        }
    }

    func fetch(predicate: NSPredicate?) -> [NSManagedObject] {
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: entityName)
        fetchRequest.predicate = predicate
        do {
            return try managedContext.fetch(fetchRequest)
        }
        catch let error as NSError {
            print("Could not fetch \(entityName). \(error.localizedDescription)")
        }
        return []
    }

    private func makeIdPredicate(_ id: UUID) -> NSPredicate {
        return NSPredicate(format: "id == %@", id as CVarArg)
    }
}
