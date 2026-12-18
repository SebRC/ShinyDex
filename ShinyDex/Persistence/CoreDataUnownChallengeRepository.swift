import CoreData

final class CoreDataUnownChallengeRepository: UnownChallengeRepository {
    private let managedContext: NSManagedObjectContext
    private let entity: NSEntityDescription

    init(managedContext: NSManagedObjectContext) {
        self.managedContext = managedContext
        entity = NSEntityDescription.entity(forEntityName: "UnownChallengeEntity", in: managedContext)!
    }

    func getAll() -> [UnownChallenge] {
        return fetch(predicate: nil).map(makeChallenge).sorted { $0.createdDate < $1.createdDate }
    }

    func save(_ challenge: UnownChallenge) {
        let challengeEntity = fetch(predicate: makePredicate(id: challenge.id)).first ?? NSManagedObject(entity: entity, insertInto: managedContext)
        challengeEntity.setValue(challenge.id, forKey: "id")
        challengeEntity.setValue(challenge.createdDate, forKey: "createdDate")
        challengeEntity.setValue(challenge.letter?.id, forKey: "letter")
        challengeEntity.setValue(challenge.unownCatchId, forKey: "unownCatchId")
        challengeEntity.setValue(challenge.targetNumber, forKey: "targetNumber")
        challengeEntity.setValue(challenge.targetCatchId, forKey: "targetCatchId")
        saveContext()
    }

    func delete(id: UUID) {
        fetch(predicate: makePredicate(id: id)).forEach(managedContext.delete)
        saveContext()
    }

    private func makeChallenge(from challengeEntity: NSManagedObject) -> UnownChallenge {
        return UnownChallenge(id: challengeEntity.value(forKey: "id") as? UUID ?? UUID(),
                              createdDate: challengeEntity.value(forKey: "createdDate") as? Date ?? .distantPast,
                              letter: (challengeEntity.value(forKey: "letter") as? String).flatMap(UnownLetter.init(id:)),
                              unownCatchId: challengeEntity.value(forKey: "unownCatchId") as? UUID,
                              targetNumber: challengeEntity.value(forKey: "targetNumber") as? Int,
                              targetCatchId: challengeEntity.value(forKey: "targetCatchId") as? UUID)
    }

    private func makePredicate(id: UUID) -> NSPredicate {
        return NSPredicate(format: "id == %@", id as CVarArg)
    }

    private func saveContext() {
        guard managedContext.hasChanges else { return }
        do {
            try managedContext.save()
        }
        catch let error as NSError {
            print("Could not save Unown challenges. \(error.localizedDescription)")
        }
    }

    private func fetch(predicate: NSPredicate?) -> [NSManagedObject] {
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: "UnownChallengeEntity")
        fetchRequest.predicate = predicate
        do {
            return try managedContext.fetch(fetchRequest)
        }
        catch let error as NSError {
            print("Could not fetch UnownChallengeEntity table. \(error.localizedDescription)")
        }
        return []
    }
}
