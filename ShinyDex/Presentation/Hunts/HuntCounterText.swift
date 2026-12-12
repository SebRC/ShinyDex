import Foundation

struct HuntCounterText: Equatable {
    struct Line: Equatable {
        let label: String
        let value: Int
    }

    let primary: Line
    let secondary: Line?
    let total: Line?

    init(primary: Line, secondary: Line?, total: Line? = nil) {
        self.primary = primary
        self.secondary = secondary
        self.total = total
    }

    init(pokemon: PokemonDetails) {
        let encounters = HuntCounterText.makeEncountersLine(for: pokemon)
        total = pokemon.phaseCount == 0 ? nil : Line(label: "Total", value: pokemon.encounters)
        if pokemon.usesChain {
            primary = Line(label: HuntCounterText.makeChainLabel(for: pokemon.settings), value: pokemon.chain)
            secondary = encounters
        }
        else {
            primary = encounters
            secondary = nil
        }
    }

    private static func makeEncountersLine(for pokemon: PokemonDetails) -> Line {
        let label = makeEncountersLabel(for: pokemon.settings)
        guard pokemon.phaseCount > 0 else {
            return Line(label: label, value: pokemon.encounters)
        }
        return Line(label: "Phase \(pokemon.phaseCount + 1) \(label.lowercased())", value: pokemon.encountersThisPhase)
    }

    private static func makeEncountersLabel(for settings: HuntSettings) -> String {
        if settings.huntMethod == .Pokeradar {
            return "Patches"
        }
        return settings.huntMethod == .Masuda || settings.huntMethod == .Gen2Breeding ? "Eggs" : "Encounters"
    }

    static func makeChainLabel(for settings: HuntSettings) -> String {
        if settings.game == .LetsGoPikachu || settings.game == .LetsGoEevee || settings.huntMethod == .Lure {
            return "Catch combo"
        }
        return settings.huntMethod == .DexNav ? "Search level" : "Chain"
    }
}
