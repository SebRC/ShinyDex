import Foundation

struct ShinyExpectationSummary: Equatable {
    let targetSharePercent: Double
    let shinyOdds: Int
    let huntMethod: HuntMethod
    let isShinyCharmActive: Bool
    let expectedEncounters: Int
    let expectedPhases: Double
}

extension ShinyExpectationSummary {
    init(place: HuntPlace) {
        self.init(targetSharePercent: place.expectation.targetSharePercent, shinyOdds: place.expectation.shinyOdds, huntMethod: place.configuration.huntMethod,
                  isShinyCharmActive: place.configuration.isShinyCharmActive, expectedEncounters: place.expectation.expectedEncounters,
                  expectedPhases: place.expectation.expectedPhases)
    }
}

final class ShinyExpectationFinder {
    private let suggester: HuntSuggester
    private let scopeReader: HuntingScopeReader
    private let getMode: GetHuntSuggestionModeHandler

    init(suggester: HuntSuggester, scopeReader: HuntingScopeReader, getMode: GetHuntSuggestionModeHandler) {
        self.suggester = suggester
        self.scopeReader = scopeReader
        self.getMode = getMode
    }

    func findMode(in scope: ActiveHuntingScope) -> HuntSuggestionMode {
        return getMode.handle(GetHuntSuggestionModeQuery()).limited(to: scope)
    }

    func findExpectation(for number: Int, at row: EncounterLocation, using technique: WildEncounterMix.Technique?, in game: Games) -> ShinyExpectationSummary? {
        let mode = findMode(in: scopeReader.readActiveScope())
        return suggester.findPlace(for: number, at: row, using: technique, in: game, mode: mode).map(ShinyExpectationSummary.init(place:))
    }
}
