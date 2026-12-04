import Foundation

struct GetAchievementsQuery {}

struct AchievementsOverview: Equatable {
    static let nextUpCount = 3

    let achievements: [Achievement]

    var nextUp: [Achievement] {
        let inProgress = achievements.filter { !$0.isHidden && !$0.isComplete && $0.countsProgress && $0.value > 0 }
        let ranked = inProgress.enumerated().sorted { lhs, rhs in
            let left = AchievementsOverview.findProgress(of: lhs.element)
            let right = AchievementsOverview.findProgress(of: rhs.element)
            return left != right ? left > right : lhs.offset < rhs.offset
        }
        return Array(ranked.prefix(AchievementsOverview.nextUpCount).map { $0.element })
    }

    fileprivate static func findProgress(of achievement: Achievement) -> Double {
        return Double(achievement.value) / Double(max(achievement.currentTarget, 1))
    }

    var unlockedCount: Int {
        return achievements.filter { $0.isUnlocked }.count
    }

    var unlockedTierCount: Int {
        return achievements.reduce(0) { $0 + $1.unlockedTierCount }
    }

    var tierCount: Int {
        return achievements.reduce(0) { $0 + $1.targets.count }
    }
}

final class GetAchievementsHandler {
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let huntRepository: HuntRepository
    private let yearlyGoalRepository: YearlyGoalRepository
    private let dailyEncountersRepository: DailyEncountersRepository
    private let getJourneys: GetJourneysHandler
    private let getBingoBoards: GetBingoBoardsHandler
    private let getBallNames: GetBallNamesHandler
    private let getAutomaticBackupStatus: GetAutomaticBackupStatusHandler
    private let getPlaybackCustomization: GetPlaybackCustomizationHandler?
    private let forms: PokemonForms
    private let evolutions: Evolutions
    private let moveCategories: MoveCategories
    private let calendar: Calendar
    private let makeCurrentDate: () -> Date
    private let scopeReader: HuntingScopeReader?

    init(catchRepository: CatchRepository, pokemonRepository: PokemonRepository, huntRepository: HuntRepository, yearlyGoalRepository: YearlyGoalRepository,
         dailyEncountersRepository: DailyEncountersRepository, getJourneys: GetJourneysHandler, getBingoBoards: GetBingoBoardsHandler, getBallNames: GetBallNamesHandler,
         getAutomaticBackupStatus: GetAutomaticBackupStatusHandler, getPlaybackCustomization: GetPlaybackCustomizationHandler? = nil, forms: PokemonForms = PokemonForms(), evolutions: Evolutions = Evolutions(evolvesFrom: []),
         moveCategories: MoveCategories = MoveCategories(), calendar: Calendar = .current, scopeReader: HuntingScopeReader? = nil, makeCurrentDate: @escaping () -> Date = Date.init) {
        self.scopeReader = scopeReader
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.huntRepository = huntRepository
        self.yearlyGoalRepository = yearlyGoalRepository
        self.dailyEncountersRepository = dailyEncountersRepository
        self.getJourneys = getJourneys
        self.getBingoBoards = getBingoBoards
        self.getBallNames = getBallNames
        self.getAutomaticBackupStatus = getAutomaticBackupStatus
        self.getPlaybackCustomization = getPlaybackCustomization
        self.forms = forms
        self.evolutions = evolutions
        self.moveCategories = moveCategories
        self.calendar = calendar
        self.makeCurrentDate = makeCurrentDate
    }

    func handle(_ query: GetAchievementsQuery) -> AchievementsOverview {
        let today = EncounterDay(containing: makeCurrentDate(), calendar: calendar)
        let bingoBoards = getBingoBoards.handle(GetBingoBoardsQuery())
        var facts = AchievementFacts(catches: catchRepository.getAll())
        facts.encountersInProgress = pokemonRepository.getAll().reduce(0) { $0 + $1.encounters }
        facts.ballNames = getBallNames.handle(GetBallNamesQuery())
        if let scope = scopeReader?.readActiveScope() {
            facts.regions = scope.regions
        }
        facts.forms = forms
        facts.evolutions = evolutions
        facts.moveCategories = moveCategories
        facts.largestHuntSize = huntRepository.getAll().map { $0.indexes.count }.max() ?? 0
        facts.longestHuntingDayStreak = HuntingDayStreaks(days: dailyEncountersRepository.getAll(), today: today, calendar: calendar).longest
        facts.yearlyGoals = yearlyGoalRepository.getAll()
        facts.completedJourneyCount = getJourneys.handle(GetJourneysQuery()).filter { $0.isComplete }.count
        facts.completedBingoLineCount = bingoBoards.reduce(0) { $0 + $1.completedLineCount }
        facts.blackoutBoardCount = bingoBoards.filter { $0.isBlackout }.count
        facts.hasAutomaticBackups = getAutomaticBackupStatus.handle(GetAutomaticBackupStatusQuery()).isOn
        facts.hasChangedPlaybackSettings = getPlaybackCustomization?.handle(GetPlaybackCustomizationQuery()).hasChangedSettings ?? false
        facts.calendar = calendar
        return AchievementsOverview(achievements: AchievementRules.evaluate(facts))
    }
}
