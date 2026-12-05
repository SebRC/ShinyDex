import Foundation

struct ShinyExpectationText {
    let expectation: ShinyExpectationSummary

    var encounters: String {
        return "~\(expectation.expectedEncounters.grouped)"
    }

    var phases: String {
        let phases = expectation.expectedPhases
        if phases < 0.05 { return "0" }
        return phases < 10 ? String(format: "~%.1f", phases) : "~\(Int(phases.rounded()).grouped)"
    }

    var odds: String {
        return "1/\(expectation.shinyOdds.grouped)"
    }

    var share: String {
        let share = expectation.targetSharePercent
        return share.rounded() == share ? "\(Int(share))%" : String(format: "%.1f%%", share)
    }

    var settings: String {
        let parts = [expectation.isShinyCharmActive ? "Shiny Charm" : nil, expectation.huntMethod == .ChainFishing ? "Chain Fishing" : nil].compactMap { $0 }
        return parts.isEmpty ? "Full odds" : parts.joined(separator: " · ")
    }
}
