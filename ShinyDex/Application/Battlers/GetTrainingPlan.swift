import Foundation

enum TrainingPlanKeys {
    static func makeSpreadKey(for catchId: CatchID) -> String {
        return "trainingPlanSpread.\(catchId.rawValue.uuidString)"
    }

    static func makeCustomTargetsKey(for catchId: CatchID) -> String {
        return "trainingPlanTargets.\(catchId.rawValue.uuidString)"
    }
}

struct SaveTrainingPlanCommand {
    let catchId: CatchID
    let spread: TrainingSpread
    var customTargets: EffortValues?
    var startingTargets: EffortValues?
}

final class SaveTrainingPlanHandler {
    private let keyValueStore: KeyValueStore

    init(keyValueStore: KeyValueStore) {
        self.keyValueStore = keyValueStore
    }

    func handle(_ command: SaveTrainingPlanCommand) {
        keyValueStore.setString(command.spread.rawValue, forKey: TrainingPlanKeys.makeSpreadKey(for: command.catchId))
        let targetsKey = TrainingPlanKeys.makeCustomTargetsKey(for: command.catchId)
        let hasOwnTargets = keyValueStore.getString(forKey: targetsKey) != nil
        if let targets = command.customTargets ?? (hasOwnTargets ? nil : command.startingTargets) {
            let limited = Stat.allCases.reduce(targets) { TrainingPlan.settingTarget($0[$1], for: $1, in: $0) }
            keyValueStore.setString(limited.encoded, forKey: targetsKey)
        }
    }
}

struct GetTrainingPlanQuery {
    let catchId: CatchID
    var spread: TrainingSpread?
    var level = BattleLevel.fifty
}

struct TrainingStatPlan: Equatable {
    let stat: Stat
    let current: Int
    let target: Int
    let remaining: Int
    let excess: Int
    let targetCeiling: Int
    let value: Int?
    let plannedValue: Int?
}

struct TrainingPlanDetails: Equatable {
    let game: Games
    let spread: TrainingSpread
    let suggestedSpread: TrainingSpread
    let isSaved: Bool
    let targets: EffortValues
    let style: AttackingStyle
    let level: BattleLevel
    let stats: [TrainingStatPlan]
    let remaining: Int
    let excess: Int
    let isComplete: Bool
}

final class GetTrainingPlanHandler {
    private let catchRepository: CatchRepository
    private let baseStats: PokemonBaseStats
    private let moveCategories: MoveCategories
    private let homeGame: CatchHomeGame
    private let keyValueStore: KeyValueStore?

    init(catchRepository: CatchRepository, baseStats: PokemonBaseStats = PokemonBaseStats(), moveCategories: MoveCategories = MoveCategories(),
         homeGame: CatchHomeGame = CatchHomeGame(), keyValueStore: KeyValueStore? = nil) {
        self.catchRepository = catchRepository
        self.baseStats = baseStats
        self.moveCategories = moveCategories
        self.homeGame = homeGame
        self.keyValueStore = keyValueStore
    }

    func handle(_ query: GetTrainingPlanQuery) -> TrainingPlanDetails? {
        guard let caught = catchRepository.get(id: query.catchId.rawValue) else { return nil }
        let assessment = BattlerAssessment(caught: caught, moveCategories: moveCategories)
        let base = baseStats.findStats(of: caught.number, formId: caught.formId)
        let suggested = TrainingPlan.suggestSpread(style: assessment.style, nature: caught.nature, base: base, isTrickRoomBattler: assessment.isTrickRoomBattler)
        let savedSpread = keyValueStore?.getString(forKey: TrainingPlanKeys.makeSpreadKey(for: query.catchId)).flatMap(TrainingSpread.init(rawValue:))
        let savedTargets = keyValueStore?.getString(forKey: TrainingPlanKeys.makeCustomTargetsKey(for: query.catchId)).map { EffortValues(encoded: $0) }
        let presetForCustom = savedSpread.flatMap { $0 == .custom ? nil : $0 } ?? suggested
        let customTargets = savedTargets ?? TrainingPlan(spread: presetForCustom, current: caught.evs, style: assessment.style, nature: caught.nature, base: base).targets
        let plan = TrainingPlan(spread: query.spread ?? savedSpread ?? suggested, current: caught.evs, style: assessment.style, nature: caught.nature, base: base,
                                customTargets: customTargets)
        let values = makeValues(of: caught, base: base, evs: caught.evs, level: query.level)
        let plannedValues = makeValues(of: caught, base: base, evs: plan.targets, level: query.level)
        return TrainingPlanDetails(
            game: homeGame.findGame(of: caught),
            spread: plan.spread,
            suggestedSpread: suggested,
            isSaved: savedSpread != nil,
            targets: plan.targets,
            style: assessment.style,
            level: query.level,
            stats: plan.stats.map { statPlan in
                TrainingStatPlan(stat: statPlan.stat, current: statPlan.current, target: statPlan.target, remaining: statPlan.remaining, excess: statPlan.excess,
                                 targetCeiling: TrainingPlan.findTargetCeiling(for: statPlan.stat, in: plan.targets),
                                 value: values[statPlan.stat.rawValue], plannedValue: plannedValues[statPlan.stat.rawValue])
            },
            remaining: plan.remaining,
            excess: plan.excess,
            isComplete: plan.isComplete)
    }

    private func makeValues(of caught: Catch, base: BaseStats?, evs: EffortValues, level: BattleLevel) -> [Int?] {
        guard let base = base else { return Array(repeating: nil, count: Stat.allCases.count) }
        return StatCalculator.calculateStats(of: caught.number, base: base, ivs: caught.ivs, evs: evs, nature: caught.nature, level: level)
    }
}
