import Foundation

enum PokemonBaseStatsLoader {
    private struct Entry: Decodable {
        let number: Int
        let stats: [Int]
        let forms: [String: [Int]]?
        let evYield: [Int]?
    }

    static func load(from resourceLoader: ResourceLoader) -> PokemonBaseStats {
        guard let entries = loadEntries(from: resourceLoader) else { return PokemonBaseStats() }
        let statCount = Stat.allCases.count
        let statsByNumber = Dictionary(entries.filter { $0.stats.count == statCount }.map { entry in
            let formStats = (entry.forms ?? [:]).filter { $0.value.count == statCount }.mapValues(BaseStats.init)
            return (entry.number, SpeciesBaseStats(standard: BaseStats(entry.stats), statsByFormId: formStats))
        }, uniquingKeysWith: { first, _ in first })
        return PokemonBaseStats(statsByNumber: statsByNumber)
    }

    static func loadEffortYields(from resourceLoader: ResourceLoader) -> EffortYields {
        guard let entries = loadEntries(from: resourceLoader) else { return EffortYields() }
        let yieldsByNumber = Dictionary(entries.compactMap { entry in
            entry.evYield.map { (entry.number, EffortValues(values: $0)) }
        }, uniquingKeysWith: { first, _ in first })
        return EffortYields(yieldsByNumber: yieldsByNumber)
    }

    private static func loadEntries(from resourceLoader: ResourceLoader) -> [Entry]? {
        guard let data = resourceLoader.loadData(ofResource: "baseStats", withExtension: "json") else { return nil }
        return try? JSONDecoder().decode([Entry].self, from: data)
    }
}
