@testable import ShinyDex

final class PokemonFixture {
    var name = "Placeholder"
    var number = -1
    var encounters = -1
    var generation = 1
    var game = Games.Red
    var huntMethod = HuntMethod.Encounters
    var isShinyCharmActive = false

    var settings: HuntSettings {
        return HuntSettings(game: game, generation: generation, huntMethod: huntMethod, isShinyCharmActive: isShinyCharmActive)
    }

    func makeDetails(chain: Int = 0, usesChain: Bool = false, probability: Double = 0, phaseCount: Int = 0, encountersThisPhase: Int? = nil) -> PokemonDetails {
        return PokemonDetails(number: number, name: name, encounters: encounters, increment: 1, settings: settings, shinyOdds: 8192,
                              chain: chain, usesChain: usesChain, probability: probability, caughtBall: "none", catchCount: 0, isBeingHunted: false,
                              phaseCount: phaseCount, encountersThisPhase: encountersThisPhase ?? encounters)
    }
}
