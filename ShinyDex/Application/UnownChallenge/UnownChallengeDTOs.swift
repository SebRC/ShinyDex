import Foundation

struct UnownChallengeDetails: Equatable {
    struct Hunt: Equatable {
        let number: Int
        let pokemonName: String
        let encounters: Int
        let isBeingHunted: Bool
        let linkableCatchCount: Int
        let linkedCatch: CatchSummary?
    }

    let id: UnownChallengeID
    let createdDate: Date
    let letter: UnownLetter?
    let unown: Hunt
    let target: Hunt?

    var stage: UnownChallenge.Stage {
        guard letter != nil else { return .huntingUnown }
        guard let target = target else { return .choosingTarget }
        return target.linkedCatch == nil ? .huntingTarget : .complete
    }

    var isComplete: Bool {
        return stage == .complete
    }

    var totalEncounters: Int {
        return [unown, target].compactMap { $0?.linkedCatch?.encounters }.reduce(0, +)
    }

    var finishedDate: Date? {
        return isComplete ? target?.linkedCatch?.caughtDate : nil
    }
}

struct UnownChallengeOverview: Equatable {
    let inProgress: [UnownChallengeDetails]
    let completed: [UnownChallengeDetails]

    init(challenges: [UnownChallengeDetails]) {
        inProgress = challenges.filter { !$0.isComplete }.sorted { $0.createdDate > $1.createdDate }
        completed = challenges.filter { $0.isComplete }.sorted { $0.finishedDate ?? $0.createdDate > $1.finishedDate ?? $1.createdDate }
    }

    var isEmpty: Bool {
        return inProgress.isEmpty && completed.isEmpty
    }
}

struct UnownTargetCandidate: Equatable {
    let number: Int
    let name: String
    let catchCount: Int
    let isInScope: Bool
}

enum UnownChallengeStep {
    case unown
    case target
}

final class UnownChallengeReader {
    private let challengeRepository: UnownChallengeRepository
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let evolutions: Evolutions
    private let forms: PokemonForms

    init(challengeRepository: UnownChallengeRepository, catchRepository: CatchRepository, pokemonRepository: PokemonRepository, evolutions: Evolutions, forms: PokemonForms) {
        self.challengeRepository = challengeRepository
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.evolutions = evolutions
        self.forms = forms
    }

    func readAll() -> [UnownChallengeDetails] {
        let challenges = challengeRepository.getAll()
        guard !challenges.isEmpty else { return [] }
        let catches = catchRepository.getAll()
        let allPokemon = pokemonRepository.getAll()
        return challenges.map { makeDetails(of: $0, among: challenges, catches: catches, allPokemon: allPokemon) }
    }

    func findLinkableCatches(for step: UnownChallengeStep, challengeId: UnownChallengeID) -> [CatchSummary] {
        let challenges = challengeRepository.getAll()
        guard let challenge = challenges.first(where: { $0.id == challengeId.rawValue }) else { return [] }
        let mapper = CatchSummaryMapper(allPokemon: pokemonRepository.getAll(), forms: forms)
        return findLinkableCatches(for: step, of: challenge, among: challenges, catches: catchRepository.getAll()).compactMap(mapper.makeSummary)
    }

    private func makeDetails(of challenge: UnownChallenge, among challenges: [UnownChallenge], catches: [Catch], allPokemon: [Pokemon]) -> UnownChallengeDetails {
        let catchesById = Dictionary(catches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let pokemonByNumber = Dictionary(allPokemon.map { ($0.number, $0) }, uniquingKeysWith: { first, _ in first })
        let mapper = CatchSummaryMapper(allPokemon: allPokemon, forms: forms)
        let letter = challenge.findCurrentLetter(in: catchesById)
        let target = challenge.targetNumber.flatMap { pokemonByNumber[$0] }.flatMap { letter?.matches($0.name) == true ? $0 : nil }
        let makeHunt = { (number: Int, name: String, step: UnownChallengeStep, linked: Catch?) in
            UnownChallengeDetails.Hunt(number: number, pokemonName: name, encounters: pokemonByNumber[number]?.encounters ?? 0,
                                       isBeingHunted: pokemonByNumber[number]?.isBeingHunted ?? false,
                                       linkableCatchCount: self.findLinkableCatches(for: step, of: challenge, among: challenges, catches: catches).count,
                                       linkedCatch: linked.flatMap(mapper.makeSummary))
        }
        return UnownChallengeDetails(
            id: UnownChallengeID(rawValue: challenge.id),
            createdDate: challenge.createdDate,
            letter: letter,
            unown: makeHunt(UnownLetter.unownNumber, pokemonByNumber[UnownLetter.unownNumber]?.name ?? "Unown", .unown, challenge.findLinkedUnown(in: catchesById)),
            target: target.map { makeHunt($0.number, $0.name, .target, challenge.findLinkedTarget(in: catchesById, evolutions: evolutions)) })
    }

    private func findLinkableCatches(for step: UnownChallengeStep, of challenge: UnownChallenge, among challenges: [UnownChallenge], catches: [Catch]) -> [Catch] {
        let linkedId = step == .unown ? challenge.unownCatchId : challenge.targetCatchId
        return catches
            .filter { caught in
                guard caught.id == linkedId || !challenges.contains(where: { $0.uses(caught.id) }) else { return false }
                switch step {
                case .unown: return UnownChallenge.isShinyUnown(caught)
                case .target: return challenge.targetNumber.map { UnownChallenge.isCatch(caught, ofTarget: $0, evolutions: evolutions) } ?? false
                }
            }
            .sorted { $0.caughtDate ?? .distantPast > $1.caughtDate ?? .distantPast }
    }
}
