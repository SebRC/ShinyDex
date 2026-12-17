import Foundation

struct EffortTrainingSpot: Equatable {
    struct Giver: Equatable {
        let number: Int
        let amount: Int
        let sharePercent: Int
        let condition: String?
    }

    let area: String
    let method: String
    let condition: String?
    let effortPerBattle: Double
    let givingPercent: Int
    let givers: [Giver]
}

extension EncounterLocation {
    static let lastGenerationWithCatchOnlySafaris = 4
    static let catchOnlyAreaNames = ["Safari Zone (", "Great Marsh"]
    static let setupPhrases = ["in slot", "during a swarm", "pokéradar", "radio", "daily chance", "honey tree", "max raid", "pillar of light", "coin case", "in bag",
                               "mr. backlot", "block points", "friend safari slot"]

    func canBeDefeated(in game: Games) -> Bool {
        return isWild && ratePercent > 0 && !isShinyLocked && isNaturalEncounter && !isCatchOnly(in: game)
    }

    var isNaturalEncounter: Bool {
        let lowercased = (condition ?? "").lowercased()
        return !EncounterLocation.setupPhrases.contains { lowercased.contains($0) }
    }

    func findRate(leading lead: EncounterAbility?) -> Int? {
        guard let lead = lead else { return nil }
        return abilityBoosts.first { $0.ability == lead }?.ratePercent
    }

    func isCatchOnly(in game: Games) -> Bool {
        guard let generation = GamesList.games[game]?.generation, generation <= EncounterLocation.lastGenerationWithCatchOnlySafaris else { return false }
        return EncounterLocation.catchOnlyAreaNames.contains { area.contains($0) }
    }
}

enum EffortTrainingSpots {
    fileprivate struct Place: Hashable {
        let area: String
        let method: String
    }

    static func findLeads(in game: Games, locations: PokemonLocations) -> [EncounterAbility] {
        let boosted = Set(locations.findAllLocations(in: game).flatMap { $0.location.abilityBoosts.map { $0.ability } })
        return [EncounterAbility.staticAbility, .magnetPull].filter { boosted.contains($0) }
    }

    static func rank(for stat: Stat, in game: Games, locations: PokemonLocations, yields: EffortYields, lead: EncounterAbility? = nil) -> [EffortTrainingSpot] {
        let wildRows = locations.findAllLocations(in: game).filter { $0.location.canBeDefeated(in: game) }
        let rowsByPlace = Dictionary(grouping: wildRows) { Place(area: $0.location.area, method: $0.location.method) }
        let spots = rowsByPlace.values.flatMap { placeRows -> [EffortTrainingSpot] in
            let givingConditions = placeRows.filter { yields.findAmount(givenOnlyTo: stat, by: $0.number) > 0 }.map { $0.location.condition }
            return removeDuplicates(givingConditions).compactMap { makeSpot(at: placeRows, during: $0, for: stat, yields: yields, lead: lead) }
        }
        return removeRepeats(spots).sorted {
            ($1.effortPerBattle, $1.givingPercent, $0.area, $0.method, $0.condition ?? "") < ($0.effortPerBattle, $0.givingPercent, $1.area, $1.method, $1.condition ?? "")
        }
    }

    fileprivate static func makeSpot(at placeRows: [(number: Int, location: EncounterLocation)], during condition: String?, for stat: Stat,
                                     yields: EffortYields, lead: EncounterAbility?) -> EffortTrainingSpot? {
        let wanted = EncounterCondition(condition)
        let members = placeRows.filter { EncounterCondition($0.location.condition).canHappen(alongside: wanted) }
        let totalRate = Double(members.map { $0.location.ratePercent }.reduce(0, +))
        guard totalRate > 0, let first = members.first else { return nil }
        let ratesByNumber = calculateRates(of: members, leading: lead, totalRate: totalRate)
        let givers = ratesByNumber.compactMap { number, rate -> (giver: EffortTrainingSpot.Giver, rate: Double)? in
            let amount = yields.findAmount(givenOnlyTo: stat, by: number)
            guard amount > 0, rate > 0 else { return nil }
            let condition = members.first { $0.number == number }?.location.condition
            let giver = EffortTrainingSpot.Giver(number: number, amount: amount, sharePercent: Int((rate * 100 / totalRate).rounded()), condition: condition)
            return (giver, rate)
        }
        guard !givers.isEmpty else { return nil }
        let effort = givers.map { $0.rate * Double($0.giver.amount) }.reduce(0, +) / totalRate
        let givingRate = givers.map { $0.rate }.reduce(0, +)
        return EffortTrainingSpot(area: first.location.area, method: first.location.method, condition: condition, effortPerBattle: effort,
                                  givingPercent: Int((givingRate * 100 / totalRate).rounded()),
                                  givers: givers.map { $0.giver }.sorted { ($1.sharePercent, $1.amount, $0.number) < ($0.sharePercent, $0.amount, $1.number) })
    }

    fileprivate static func calculateRates(of members: [(number: Int, location: EncounterLocation)], leading lead: EncounterAbility?,
                                           totalRate: Double) -> [Int: Double] {
        let boostedRows = members.filter { $0.location.findRate(leading: lead) != nil }
        let unboostedRows = members.filter { $0.location.findRate(leading: lead) == nil }
        let boostedTotal = Double(boostedRows.compactMap { $0.location.findRate(leading: lead) }.reduce(0, +))
        let unboostedTotal = Double(unboostedRows.map { $0.location.ratePercent }.reduce(0, +))
        let unboostedScale = boostedRows.isEmpty || unboostedTotal == 0 ? 1 : max(totalRate - boostedTotal, 0) / unboostedTotal
        var ratesByNumber = [Int: Double]()
        for row in boostedRows {
            ratesByNumber[row.number, default: 0] += Double(row.location.findRate(leading: lead) ?? 0)
        }
        for row in unboostedRows {
            ratesByNumber[row.number, default: 0] += Double(row.location.ratePercent) * unboostedScale
        }
        return ratesByNumber
    }

    fileprivate static func removeDuplicates(_ conditions: [String?]) -> [String?] {
        return conditions.reduce(into: [String?]()) { unique, condition in
            if !unique.contains(condition) { unique.append(condition) }
        }.sorted { ($0 ?? "") < ($1 ?? "") }
    }

    fileprivate static func removeRepeats(_ spots: [EffortTrainingSpot]) -> [EffortTrainingSpot] {
        return spots.reduce(into: [EffortTrainingSpot]()) { kept, spot in
            let isRepeat = kept.contains { $0.area == spot.area && $0.method == spot.method && $0.givers == spot.givers && $0.effortPerBattle == spot.effortPerBattle }
            if !isRepeat { kept.append(spot) }
        }
    }
}
