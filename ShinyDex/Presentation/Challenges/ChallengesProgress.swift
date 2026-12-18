import Foundation

struct ChallengesProgress {
    let bingoBoardCount: Int
    let bingoLineCount: Int
    let unownChallenges: UnownChallengeOverview

    var bingoText: String {
        guard bingoBoardCount > 0 else { return "3×3, 4×4 and 5×5 shiny bingo boards" }
        switch bingoLineCount {
        case 0: return boardsText
        case 1: return "\(boardsText) · 1 bingo"
        default: return "\(boardsText) · \(bingoLineCount) bingos"
        }
    }

    var unownText: String {
        return unownChallenges.summaryText ?? "Hunt an Unown, then its letter"
    }

    var overallText: String {
        let parts = [currentBingoText, currentUnownText].compactMap { $0 }
        return parts.isEmpty ? "Shiny Bingo and the Unown Challenge" : parts.joined(separator: " · ")
    }

    private var boardsText: String {
        return bingoBoardCount == 1 ? "1 board" : "\(bingoBoardCount) boards"
    }

    private var currentBingoText: String? {
        guard bingoBoardCount > 0 else { return nil }
        return bingoBoardCount == 1 ? "1 bingo board" : "\(bingoBoardCount) bingo boards"
    }

    private var currentUnownText: String? {
        guard !unownChallenges.isEmpty else { return nil }
        if unownChallenges.inProgress.count == 1 { return unownChallenges.inProgress.first?.progressText }
        let count = unownChallenges.inProgress.count + unownChallenges.completed.count
        return count == 1 ? "1 Unown challenge" : "\(count) Unown challenges"
    }
}

extension AppContainer {
    func readChallengesProgress(from summary: MenuSummary) -> ChallengesProgress {
        return ChallengesProgress(bingoBoardCount: summary.bingoBoardCount, bingoLineCount: summary.bingoLineCount,
                                  unownChallenges: getUnownChallenges.handle(GetUnownChallengesQuery()))
    }
}
