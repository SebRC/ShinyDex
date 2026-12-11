import Foundation

class Pokemon: NSObject {
	var name: String
	var number: Int
	var encounters: Int
	var chain = 0
	var phases = [HuntPhase]()
	var caughtDescription: String
	var caughtBall: String
	var isBeingHunted: Bool
	var generation: Int
	var isShinyCharmActive: Bool
	var shinyOdds: Int
	var huntMethod: HuntMethod
	var increment: Int
    var game: Games

	init(name: String, number: Int, encounters: Int, caughtDescription: String, caughtBall: String, isBeingHunted: Bool, generation: Int, isShinyCharmActive: Bool, shinyOdds: Int, huntMethod: HuntMethod, increment: Int, game: Games) {
		self.name = name
		self.number = number
		self.encounters = encounters
		self.caughtDescription = caughtDescription
		self.caughtBall = caughtBall
		self.isBeingHunted = isBeingHunted
		self.generation = generation
		self.isShinyCharmActive = isShinyCharmActive
		self.shinyOdds = shinyOdds
		self.huntMethod = huntMethod
		self.increment = increment
		self.game = game
	}

	convenience init(newlyAddedNamed name: String, number: Int) {
		self.init(name: name, number: number, encounters: 0, caughtDescription: "Not Caught", caughtBall: "none", isBeingHunted: false, generation: 2, isShinyCharmActive: false, shinyOdds: 8192, huntMethod: .Encounters, increment: 1, game: .Red)
	}

	override init() {
		self.name = "Placeholder"
		self.number = -1
		self.caughtDescription = "Placeholder"
		self.encounters = -1
		self.isBeingHunted = false
		self.caughtBall = "Placeholder"
		self.generation = 1
		self.isShinyCharmActive = false
		self.shinyOdds = 8192
		self.huntMethod = HuntMethod.Encounters
		self.increment = 1
        self.game = Games.Red
	}
}

extension Pokemon {
    var phaseStartEncounters: Int {
        return phases.last?.encounters ?? 0
    }

    var encountersThisPhase: Int {
        return countEncountersThisPhase(from: encounters)
    }

    func countEncountersThisPhase(from totalEncounters: Int) -> Int {
        return max(totalEncounters - phaseStartEncounters, 0)
    }

    func insertEarlierPhase(catchId: UUID, encounters phaseEncounters: Int, at index: Int) {
        let position = min(max(index, 0), phases.count)
        let startOfInserted = position == 0 ? 0 : phases[position - 1].encounters
        let shifted = phases[position...].map { HuntPhase(catchId: $0.catchId, encounters: $0.encounters + phaseEncounters) }
        phases = Array(phases[..<position]) + [HuntPhase(catchId: catchId, encounters: startOfInserted + phaseEncounters)] + shifted
        encounters += phaseEncounters
    }
}
