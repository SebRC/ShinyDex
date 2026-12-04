import Foundation

struct HuntingScopeDetails: Equatable {
    let scope: HuntingScope
    let ownedGames: [Games]
    let activeGames: [Games]
    let regions: [Int]
    let isLimited: Bool
    let countedCatchCount: Int
    let totalCatchCount: Int
}

struct GetHuntingScopeQuery {}

final class GetHuntingScopeHandler {
    private let scopeReader: HuntingScopeReader
    private let catchRepository: CatchRepository

    init(scopeReader: HuntingScopeReader, catchRepository: CatchRepository) {
        self.scopeReader = scopeReader
        self.catchRepository = catchRepository
    }

    func handle(_ query: GetHuntingScopeQuery) -> HuntingScopeDetails {
        let scope = scopeReader.readScope()
        let owned = scopeReader.findOwnedGames()
        let active = ActiveHuntingScope(scope: scope, ownedGames: owned)
        let caught = catchRepository.getAll().filter { !$0.isFailed }
        return HuntingScopeDetails(scope: scope,
                                   ownedGames: Games.allCases.filter(owned.contains),
                                   activeGames: Games.allCases.filter(active.includes),
                                   regions: active.regions,
                                   isLimited: active.isLimited,
                                   countedCatchCount: caught.filter(active.counts).count,
                                   totalCatchCount: caught.count)
    }
}

struct SaveHuntingScopeCommand {
    let scope: HuntingScope
}

final class SaveHuntingScopeHandler {
    private let scopeReader: HuntingScopeReader

    init(scopeReader: HuntingScopeReader) {
        self.scopeReader = scopeReader
    }

    func handle(_ command: SaveHuntingScopeCommand) {
        scopeReader.write(command.scope)
    }
}
