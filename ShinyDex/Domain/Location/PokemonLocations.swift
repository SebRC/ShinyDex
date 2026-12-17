import Foundation

enum EncounterAbility: Equatable {
    case staticAbility
    case magnetPull
}

struct EncounterLocation: Equatable {
    struct RepelTrick: Equatable {
        let leadLevel: Int
        let ratePercent: Int
        var withPressureRatePercent: Int? = nil
        var encounterPercent = 100
        var withPressureEncounterPercent: Int? = nil
    }

    struct KeenEyeBoost: Equatable {
        let leadLevel: Int
        let ratePercent: Int
    }

    struct AbilityBoost: Equatable {
        let ability: EncounterAbility
        let ratePercent: Int
    }

    let area: String
    let method: String
    let minimumLevel: Int
    let maximumLevel: Int
    let ratePercent: Int
    let condition: String?
    var repelTrick: RepelTrick? = nil
    var abilityBoosts: [AbilityBoost] = []
    var keenEyeBoost: KeenEyeBoost? = nil
    var isShinyLocked = false
    var isSpedUpByAbilities = false

    fileprivate static let nonWildMethods: Set<String> = ["Gift", "Gift egg", "In-game trade", "Static encounter", "Horde encounter", "Max Raid Battle", "Dynamax Adventure"]

    var isWild: Bool {
        return !EncounterLocation.nonWildMethods.contains(method) && !method.hasPrefix("Roaming")
    }

    var placeIdentifier: String {
        return [area, method, condition ?? ""].joined(separator: "|")
    }
}

struct PokemonLocations {
    fileprivate let locationsByGame: [Games: [Int: [EncounterLocation]]]

    init(locationsByGame: [Games: [Int: [EncounterLocation]]] = [:]) {
        self.locationsByGame = locationsByGame
    }

    func hasData(for game: Games) -> Bool {
        return locationsByGame[game] != nil
    }

    func findLocations(of number: Int, in game: Games) -> [EncounterLocation] {
        return locationsByGame[game]?[number] ?? []
    }

    func findAllLocations(in game: Games) -> [(number: Int, location: EncounterLocation)] {
        return (locationsByGame[game] ?? [:]).flatMap { number, locations in locations.map { (number, $0) } }
    }

    func findNeighbours(of location: EncounterLocation, for number: Int, in game: Games) -> [(number: Int, location: EncounterLocation)] {
        let condition = EncounterCondition(location.condition)
        return (locationsByGame[game] ?? [:]).flatMap { other, otherLocations in
            other == number ? [] : otherLocations.filter { candidate in
                candidate.area == location.area && candidate.method == location.method && EncounterCondition(candidate.condition).canHappen(alongside: condition)
            }.map { (other, $0) }
        }
    }
}
