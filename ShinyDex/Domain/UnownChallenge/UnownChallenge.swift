import Foundation

struct UnownChallenge: Equatable {
    enum Stage: Equatable {
        case huntingUnown
        case choosingTarget
        case huntingTarget
        case complete
    }

    let id: UUID
    let createdDate: Date
    private(set) var letter: UnownLetter?
    private(set) var unownCatchId: UUID?
    private(set) var targetNumber: Int?
    private(set) var targetCatchId: UUID?

    init(id: UUID = UUID(), createdDate: Date, letter: UnownLetter? = nil, unownCatchId: UUID? = nil, targetNumber: Int? = nil, targetCatchId: UUID? = nil) {
        self.id = id
        self.createdDate = createdDate
        self.letter = letter
        self.unownCatchId = unownCatchId
        self.targetNumber = targetNumber
        self.targetCatchId = targetCatchId
    }

    mutating func recordLetter(_ letter: UnownLetter) {
        self.letter = letter
    }

    mutating func linkUnown(_ catchId: UUID, letter: UnownLetter) {
        unownCatchId = catchId
        self.letter = letter
    }

    mutating func resetUnown() {
        unownCatchId = nil
        letter = nil
    }

    mutating func chooseTarget(_ number: Int) {
        guard number != targetNumber else { return }
        targetNumber = number
        targetCatchId = nil
    }

    mutating func linkTarget(_ catchId: UUID?) {
        targetCatchId = catchId
    }

    func uses(_ catchId: UUID) -> Bool {
        return unownCatchId == catchId || targetCatchId == catchId
    }

    func findLinkedUnown(in catchesById: [UUID: Catch]) -> Catch? {
        return unownCatchId.flatMap { catchesById[$0] }.flatMap { UnownChallenge.isShinyUnown($0) ? $0 : nil }
    }

    func findCurrentLetter(in catchesById: [UUID: Catch]) -> UnownLetter? {
        return findLinkedUnown(in: catchesById).flatMap { UnownLetter(formId: $0.formId) } ?? letter
    }

    func findLinkedTarget(in catchesById: [UUID: Catch], evolutions: Evolutions) -> Catch? {
        guard let targetNumber = targetNumber, let caught = targetCatchId.flatMap({ catchesById[$0] }),
              UnownChallenge.isCatch(caught, ofTarget: targetNumber, evolutions: evolutions) else { return nil }
        return caught
    }

    static func isShinyUnown(_ caught: Catch) -> Bool {
        return !caught.isFailed && caught.number == UnownLetter.unownNumber
    }

    static func isCatch(_ caught: Catch, ofTarget target: Int, evolutions: Evolutions) -> Bool {
        guard !caught.isFailed else { return false }
        let firstStage = caught.evolvedFrom ?? caught.number
        let wasTargetWhileEvolving = evolutions.isEarlierStage(firstStage, of: target) && evolutions.isEarlierStage(target, of: caught.number)
        return caught.number == target || firstStage == target || wasTargetWhileEvolving
    }
}
