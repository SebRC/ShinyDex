import Foundation

class Catch {
    static let maximumNicknameLength = 12
    static let maximumMoveCount = 4
    static let levelRange = 1...100

    var id: UUID
    var number: Int
    var caughtBall: String
    var game: Games
    var huntMethod: HuntMethod
    var encounters: Int
    var isShinyCharmActive: Bool
    var caughtDate: Date?
    var isFailed: Bool
    var evs: EffortValues
    var evolvedFrom: Int?
    var nickname: String? {
        didSet { nickname = Catch.normalizeNickname(nickname) }
    }
    var gender: Gender?
    var nature: Nature?
    var ivs: IndividualValues
    var formId: String?
    var encounterTotalAtFind: Int?
    var ability: String?
    var moves: [Int] {
        didSet { moves = Catch.normalizeMoves(moves) }
    }
    var level: Int? {
        didSet { level = Catch.normalizeLevel(level) }
    }
    var phases = [CatchPhase]()
    var legacyPhaseCatchIds = [UUID]()
    var legacyLinkedPhaseCatchIds = [UUID]()

    var phaseCatchIds: [UUID] {
        return phases.map { $0.catchId }
    }

    init(id: UUID, number: Int, caughtBall: String, game: Games, huntMethod: HuntMethod, encounters: Int, isShinyCharmActive: Bool, caughtDate: Date?, isFailed: Bool, evs: EffortValues, evolvedFrom: Int?,
         nickname: String? = nil, gender: Gender? = nil, nature: Nature? = nil, ivs: IndividualValues = IndividualValues(), formId: String? = nil, encounterTotalAtFind: Int? = nil, ability: String? = nil, moves: [Int] = [], level: Int? = nil, phases: [CatchPhase] = [],
         legacyPhaseCatchIds: [UUID] = [], legacyLinkedPhaseCatchIds: [UUID] = []) {
        self.id = id
        self.number = number
        self.caughtBall = caughtBall
        self.game = game
        self.huntMethod = huntMethod
        self.encounters = encounters
        self.isShinyCharmActive = isShinyCharmActive
        self.caughtDate = caughtDate
        self.isFailed = isFailed
        self.evs = evs
        self.evolvedFrom = evolvedFrom
        self.nickname = Catch.normalizeNickname(nickname)
        self.gender = gender
        self.nature = nature
        self.ivs = ivs
        self.formId = formId
        self.encounterTotalAtFind = encounterTotalAtFind
        self.ability = ability
        self.moves = Catch.normalizeMoves(moves)
        self.level = Catch.normalizeLevel(level)
        self.phases = phases
        self.legacyPhaseCatchIds = legacyPhaseCatchIds
        self.legacyLinkedPhaseCatchIds = legacyLinkedPhaseCatchIds
    }

    var hasLegacyPhases: Bool {
        return !legacyPhaseCatchIds.isEmpty
    }

    func convertLegacyPhases(using catchesById: [UUID: Catch]) {
        guard hasLegacyPhases else { return }
        let linked = Set(legacyLinkedPhaseCatchIds)
        let foundDuringHunt = CatchRules.sortedByKnownDateFirst(legacyPhaseCatchIds.compactMap { catchesById[$0] })
            .filter { !linked.contains($0.id) && wasFoundDuringHunt($0) }
        var mark = 0
        var marks = [UUID: Int]()
        for phase in foundDuringHunt {
            mark += phase.encounters
            marks[phase.id] = mark
        }
        phases += legacyPhaseCatchIds.filter { id in !phases.contains { $0.catchId == id } }.map { CatchPhase(catchId: $0, foundAt: marks[$0]) }
        legacyPhaseCatchIds = []
        legacyLinkedPhaseCatchIds = []
        removeEarlierPhaseEncounters(using: catchesById)
    }

    func removeEarlierPhaseEncounters(using catchesById: [UUID: Catch]) {
        let marked = phases.compactMap { phase in phase.foundAt.map { (catchId: phase.catchId, mark: $0) } }
        guard let latest = marked.max(by: { $0.mark < $1.mark }), encounters >= latest.mark,
              let foundAtTotal = encounterTotalAtFind, let latestFoundAtTotal = catchesById[latest.catchId]?.encounterTotalAtFind,
              foundAtTotal - latestFoundAtTotal < encounters else { return }
        encounters -= latest.mark
    }

    func findPhase(_ catchId: UUID) -> CatchPhase? {
        return phases.first { $0.catchId == catchId }
    }

    private func wasFoundDuringHunt(_ phase: Catch) -> Bool {
        guard let phaseFind = phase.encounterTotalAtFind, let catchFind = encounterTotalAtFind else { return true }
        return catchFind - phaseFind < encounters
    }

    init(number: Int, caughtBall: String, game: Games, huntMethod: HuntMethod, encounters: Int, isShinyCharmActive: Bool, caughtDate: Date?, isFailed: Bool = false) {
        self.id = UUID()
        self.number = number
        self.caughtBall = caughtBall
        self.game = game
        self.huntMethod = huntMethod
        self.encounters = encounters
        self.isShinyCharmActive = isShinyCharmActive
        self.caughtDate = caughtDate
        self.isFailed = isFailed
        self.evs = EffortValues()
        self.evolvedFrom = nil
        self.ivs = IndividualValues()
        self.moves = []
    }

    func matchesForm(_ targetFormId: String?) -> Bool {
        return targetFormId == nil || formId == targetFormId
    }

    static func normalizeMoves(_ moves: [Int]) -> [Int] {
        var unique = [Int]()
        for move in moves where move > 0 && !unique.contains(move) {
            unique.append(move)
        }
        return Array(unique.prefix(maximumMoveCount))
    }

    static func normalizeLevel(_ level: Int?) -> Int? {
        return level.map { min(max($0, levelRange.lowerBound), levelRange.upperBound) }
    }

    static func normalizeNickname(_ nickname: String?) -> String? {
        guard let trimmed = nickname?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(maximumNicknameLength))
    }

    convenience init(pokemon: Pokemon, caughtBall: String, caughtDate: Date?, isFailed: Bool = false, formId: String? = nil) {
        self.init(number: pokemon.number,
                  caughtBall: caughtBall,
                  game: pokemon.game,
                  huntMethod: pokemon.huntMethod,
                  encounters: pokemon.encounters,
                  isShinyCharmActive: pokemon.isShinyCharmActive,
                  caughtDate: caughtDate,
                  isFailed: isFailed)
        self.formId = formId
    }
}
