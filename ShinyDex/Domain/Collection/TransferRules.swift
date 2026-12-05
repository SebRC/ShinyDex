import Foundation

enum TransferRules {
    fileprivate static let lastNationalDexNumberByGeneration = [1: 151, 2: 251, 3: 386, 4: 493, 5: 649, 6: 721, 7: 809, 8: 905, 9: 1025]
    fileprivate static let firstHomeGeneration = 8
    fileprivate static let virtualConsoleBankGeneration = 7
    fileprivate static let timeCapsuleGenerations = 1...2
    fileprivate static let letsGoGames: Set<Games> = [.LetsGoPikachu, .LetsGoEevee]

    static func canMove(number: Int, from source: Games, to target: Games) -> Bool {
        guard let sourceGeneration = findGeneration(of: source), let targetGeneration = findGeneration(of: target),
              let lastNumber = lastNationalDexNumberByGeneration[targetGeneration], number + 1 <= lastNumber else { return false }
        if targetGeneration >= firstHomeGeneration {
            return true
        }
        if sourceGeneration >= firstHomeGeneration {
            return false
        }
        if letsGoGames.contains(source) || letsGoGames.contains(target) {
            return letsGoGames.contains(source) && letsGoGames.contains(target)
        }
        if timeCapsuleGenerations.contains(targetGeneration) {
            return timeCapsuleGenerations.contains(sourceGeneration)
        }
        if targetGeneration == virtualConsoleBankGeneration {
            return sourceGeneration <= targetGeneration
        }
        return !timeCapsuleGenerations.contains(sourceGeneration) && sourceGeneration <= targetGeneration
    }

    fileprivate static func findGeneration(of game: Games) -> Int? {
        return GamesList.games[game]?.generation
    }
}
