import Foundation

struct WildEncounterMix: Equatable {
    enum Habitat: CaseIterable, Equatable {
        case land
        case water
        case tree
        case rock
        case surf
    }

    enum Technique: String, CaseIterable, Equatable {
        case repel
        case repelWithPressure
        case keenEye
        case staticAbility
        case magnetPull
    }

    struct Share: Equatable {
        let number: Int
        let ratePercent: Int
    }

    let area: String
    let method: String
    let shares: [Share]

    static func findAreas(for number: Int, in game: Games, locations: PokemonLocations) -> [EncounterLocation] {
        return locations.findLocations(of: number, in: game).filter { $0.isWild && !$0.isShinyLocked && $0.ratePercent > 0 }
    }

    static func find(for number: Int, in game: Games, habitat: Habitat, locations: PokemonLocations) -> WildEncounterMix? {
        let suited = findAreas(for: number, in: game, locations: locations).filter { findHabitat(of: $0) == habitat }
        guard let best = suited.max(by: { $0.ratePercent < $1.ratePercent }) else { return nil }
        return make(for: number, at: best, using: nil, in: game, locations: locations)
    }

    static func make(for number: Int, at row: EncounterLocation, using technique: Technique?, in game: Games, locations: PokemonLocations) -> WildEncounterMix {
        var rowsByNumber = [Int: EncounterLocation]()
        for neighbour in locations.findNeighbours(of: row, for: number, in: game) where neighbour.location.isWild && neighbour.location.ratePercent > 0 {
            if neighbour.location.ratePercent > rowsByNumber[neighbour.number]?.ratePercent ?? 0 {
                rowsByNumber[neighbour.number] = neighbour.location
            }
        }
        let targetRate = technique.flatMap { findRate(of: row, using: $0) } ?? row.ratePercent
        let neighbours = rowsByNumber.filter { !isRepelled($0.value, by: technique, leadLevel: row.repelTrick?.leadLevel) }
        var ratesByNumber = [number: targetRate]
        var boosted = Set<Int>()
        if let technique = technique, technique == .staticAbility || technique == .magnetPull {
            for (other, otherRow) in neighbours {
                if let rate = findRate(of: otherRow, using: technique) {
                    ratesByNumber[other] = rate
                    boosted.insert(other)
                }
            }
        }
        let unboosted = neighbours.filter { !boosted.contains($0.key) }
        if technique == nil {
            unboosted.forEach { ratesByNumber[$0.key] = $0.value.ratePercent }
        }
        else {
            let remaining = max(100 - ratesByNumber.values.reduce(0, +), 0)
            let unboostedTotal = unboosted.values.reduce(0) { $0 + $1.ratePercent }
            for (other, otherRow) in unboosted where unboostedTotal > 0 {
                ratesByNumber[other] = Int((Double(remaining * otherRow.ratePercent) / Double(unboostedTotal)).rounded())
            }
        }
        let shares: [Share] = ratesByNumber.filter { $0.value > 0 }.map { Share(number: $0.key, ratePercent: $0.value) }
        let sortedShares = shares.sorted { (lhs: Share, rhs: Share) -> Bool in
            lhs.ratePercent == rhs.ratePercent ? lhs.number < rhs.number : lhs.ratePercent > rhs.ratePercent
        }
        return WildEncounterMix(area: row.area, method: row.method, shares: sortedShares)
    }

    static func findTechniques(at row: EncounterLocation) -> [Technique] {
        return Technique.allCases.filter { findRate(of: row, using: $0) != nil }
    }

    static func isFishing(_ row: EncounterLocation) -> Bool {
        return row.method.contains("Rod")
    }

    static func findHabitat(of row: EncounterLocation) -> Habitat {
        if isFishing(row) { return .water }
        if row.method.hasPrefix("Surfing") { return .surf }
        if row.method.hasPrefix("Headbutt") { return .tree }
        if row.method == "Rock Smash" { return .rock }
        return .land
    }

    func makeSequence(length: Int) -> [Int] {
        guard !shares.isEmpty else { return [] }
        let total = shares.reduce(0) { $0 + $1.ratePercent }
        var credits = shares.map { _ in 0 }
        return (0..<max(length, 0)).map { _ in
            for index in shares.indices {
                credits[index] += shares[index].ratePercent
            }
            let chosen = credits.indices.max { credits[$0] < credits[$1] || (credits[$0] == credits[$1] && $0 > $1) } ?? 0
            credits[chosen] -= total
            return shares[chosen].number
        }
    }

    static func findLeadLevel(at row: EncounterLocation, for technique: Technique) -> Int? {
        switch technique {
        case .repel, .repelWithPressure: return row.repelTrick?.leadLevel
        case .keenEye: return row.keenEyeBoost?.leadLevel
        case .staticAbility, .magnetPull: return nil
        }
    }

    static func findRate(of row: EncounterLocation, using technique: Technique) -> Int? {
        switch technique {
        case .repel: return row.repelTrick?.ratePercent
        case .repelWithPressure: return row.repelTrick?.withPressureRatePercent
        case .keenEye: return row.keenEyeBoost?.ratePercent
        case .staticAbility: return row.abilityBoosts.first { $0.ability == .staticAbility }?.ratePercent
        case .magnetPull: return row.abilityBoosts.first { $0.ability == .magnetPull }?.ratePercent
        }
    }

    fileprivate static func isRepelled(_ row: EncounterLocation, by technique: Technique?, leadLevel: Int?) -> Bool {
        guard technique == .repel || technique == .repelWithPressure, let leadLevel = leadLevel else { return false }
        return row.maximumLevel > 0 && row.maximumLevel < leadLevel
    }
}
