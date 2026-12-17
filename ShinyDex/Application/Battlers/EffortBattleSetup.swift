import Foundation

enum EffortBattleKeys {
    static func makeOpponentKey(for catchId: CatchID) -> String {
        return "effortBattleOpponent.\(catchId.rawValue.uuidString)"
    }

    static func makeItemKey(for catchId: CatchID) -> String {
        return "effortBattleItem.\(catchId.rawValue.uuidString)"
    }

    static func makePokerusKey(for catchId: CatchID) -> String {
        return "effortBattlePokerus.\(catchId.rawValue.uuidString)"
    }
}

struct GetEffortBattleSetupQuery {
    let catchId: CatchID
}

struct EffortBattleSetup: Equatable {
    struct Opponent: Equatable {
        let number: Int
        let name: String
        let yield: EffortValues
    }

    let game: Games
    let givesEffortValues: Bool
    let opponent: Opponent?
    let item: EffortItem
    let hasPokerus: Bool
    let items: [EffortItem]
    let powerItemBonus: Int
    let gain: EffortValues
}

struct SaveEffortBattleSetupCommand {
    let catchId: CatchID
    let opponentNumber: Int?
    let item: EffortItem
    let hasPokerus: Bool
}

struct LogEffortBattleCommand {
    let catchId: CatchID
}

final class GetEffortBattleSetupHandler {
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let yields: EffortYields
    private let keyValueStore: KeyValueStore
    private let homeGame: CatchHomeGame

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository, yields: EffortYields, keyValueStore: KeyValueStore,
         homeGame: CatchHomeGame = CatchHomeGame()) {
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.yields = yields
        self.keyValueStore = keyValueStore
        self.homeGame = homeGame
    }

    func handle(_ query: GetEffortBattleSetupQuery) -> EffortBattleSetup? {
        guard let caught = catchRepository.get(id: query.catchId.rawValue) else { return nil }
        let game = homeGame.findGame(of: caught)
        let generation = GamesList.games[game]?.generation ?? 0
        let items = EffortItem.findItems(forGeneration: generation)
        let savedItem = keyValueStore.getString(forKey: EffortBattleKeys.makeItemKey(for: query.catchId)).flatMap(EffortItem.init(rawValue:)) ?? .none
        let item = items.contains(savedItem) ? savedItem : .none
        let hasPokerus = keyValueStore.getBool(forKey: EffortBattleKeys.makePokerusKey(for: query.catchId))
        let opponent = keyValueStore.getString(forKey: EffortBattleKeys.makeOpponentKey(for: query.catchId)).flatMap(Int.init)
            .flatMap { pokemonRepository.get(number: $0) }
            .map { EffortBattleSetup.Opponent(number: $0.number, name: $0.name, yield: yields.findYield(of: $0.number)) }
        let battle = EffortBattle(opponentYield: opponent?.yield ?? EffortValues(), item: item, hasPokerus: hasPokerus, generation: generation)
        let gain = opponent != nil && game.givesEffortValues ? battle.calculateGain() : EffortValues()
        return EffortBattleSetup(game: game, givesEffortValues: game.givesEffortValues, opponent: opponent, item: item, hasPokerus: hasPokerus,
                                 items: items, powerItemBonus: battle.powerItemBonus, gain: gain)
    }
}

final class SaveEffortBattleSetupHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: SaveEffortBattleSetupCommand) {
        keyValueStore.setString(command.opponentNumber.map(String.init), forKey: EffortBattleKeys.makeOpponentKey(for: command.catchId))
        keyValueStore.setString(command.item == .none ? nil : command.item.rawValue, forKey: EffortBattleKeys.makeItemKey(for: command.catchId))
        keyValueStore.set(command.hasPokerus, forKey: EffortBattleKeys.makePokerusKey(for: command.catchId))
    }
}

final class LogEffortBattleHandler {
    private let catchRepository: CatchRepository
    private let getSetup: GetEffortBattleSetupHandler

    init(catchRepository: CatchRepository, getSetup: GetEffortBattleSetupHandler) {
        self.catchRepository = catchRepository
        self.getSetup = getSetup
    }

    @discardableResult
    func handle(_ command: LogEffortBattleCommand) -> Bool {
        guard let caught = catchRepository.get(id: command.catchId.rawValue), let setup = getSetup.handle(GetEffortBattleSetupQuery(catchId: command.catchId)),
              setup.opponent != nil, !setup.gain.isEmpty else { return false }
        let updated = caught.evs.adding(setup.gain)
        guard updated != caught.evs else { return false }
        caught.evs = updated
        catchRepository.update(caught)
        return catchRepository.save()
    }
}
