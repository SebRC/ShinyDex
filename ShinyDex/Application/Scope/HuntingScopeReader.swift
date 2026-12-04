import Foundation

enum HuntingScopeKeys {
    static let mode = "huntingScopeMode"
    static let generation = "huntingScopeGeneration"
    static let isFullOddsOnly = "huntingScopeFullOddsOnly"
}

final class HuntingScopeReader {
    fileprivate static let ownedGamesMode = "ownedGames"
    fileprivate static let generationMode = "generation"

    private let keyValueStore: KeyValueStore
    private let saveFileRepository: SaveFileRepository

    init(keyValueStore: KeyValueStore, saveFileRepository: SaveFileRepository) {
        self.keyValueStore = keyValueStore
        self.saveFileRepository = saveFileRepository
    }

    func readScope() -> HuntingScope {
        let isFullOddsOnly = keyValueStore.getBool(forKey: HuntingScopeKeys.isFullOddsOnly)
        switch keyValueStore.getString(forKey: HuntingScopeKeys.mode) {
        case HuntingScopeReader.ownedGamesMode:
            return HuntingScope(mode: .ownedGames, isFullOddsOnly: isFullOddsOnly)
        case HuntingScopeReader.generationMode:
            let generation = keyValueStore.getString(forKey: HuntingScopeKeys.generation).flatMap { Int($0) } ?? HuntingScope.highestGeneration
            return HuntingScope(mode: .upToGeneration(generation), isFullOddsOnly: isFullOddsOnly)
        default:
            return HuntingScope(mode: .everything, isFullOddsOnly: isFullOddsOnly)
        }
    }

    func findOwnedGames() -> Set<Games> {
        return Set(saveFileRepository.getAll().map { $0.game })
    }

    func readActiveScope() -> ActiveHuntingScope {
        return ActiveHuntingScope(scope: readScope(), ownedGames: findOwnedGames())
    }

    func write(_ scope: HuntingScope) {
        switch scope.mode {
        case .everything:
            keyValueStore.setString(nil, forKey: HuntingScopeKeys.mode)
        case .ownedGames:
            keyValueStore.setString(HuntingScopeReader.ownedGamesMode, forKey: HuntingScopeKeys.mode)
        case .upToGeneration(let generation):
            keyValueStore.setString(HuntingScopeReader.generationMode, forKey: HuntingScopeKeys.mode)
            keyValueStore.setString(String(generation), forKey: HuntingScopeKeys.generation)
        }
        keyValueStore.set(scope.isFullOddsOnly, forKey: HuntingScopeKeys.isFullOddsOnly)
    }
}

final class ScopedCatchRepository: CatchRepository {
    private let catchRepository: CatchRepository
    private let scopeReader: HuntingScopeReader

    init(catchRepository: CatchRepository, scopeReader: HuntingScopeReader) {
        self.catchRepository = catchRepository
        self.scopeReader = scopeReader
    }

    func getAll() -> [Catch] {
        let scope = scopeReader.readActiveScope()
        return catchRepository.getAll().filter(scope.counts)
    }

    func getAll(number: Int) -> [Catch] {
        let scope = scopeReader.readActiveScope()
        return catchRepository.getAll(number: number).filter(scope.counts)
    }

    func get(id: UUID) -> Catch? {
        return catchRepository.get(id: id)
    }

    func insert(_ caught: Catch) {
        catchRepository.insert(caught)
    }

    func update(_ caught: Catch) {
        catchRepository.update(caught)
    }

    func delete(_ caught: Catch) {
        catchRepository.delete(caught)
    }

    @discardableResult
    func save() -> Bool {
        return catchRepository.save()
    }
}
