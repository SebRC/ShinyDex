import Foundation

struct EncounterArea: Equatable {
    enum Technique: String, Equatable {
        case repel
        case repelWithPressure
        case keenEye
        case staticAbility
        case magnetPull
    }

    struct TechniqueOption: Equatable {
        let technique: Technique
        let ratePercent: Int
        let leadLevel: Int?
    }

    let id: String
    let area: String
    let method: String
    let condition: String?
    let ratePercent: Int
    let techniques: [TechniqueOption]
}

extension EncounterArea {
    init(row: EncounterLocation) {
        let techniques = WildEncounterMix.findTechniques(at: row).compactMap { technique -> EncounterArea.TechniqueOption? in
            guard let mapped = EncounterArea.Technique(rawValue: technique.rawValue), let rate = WildEncounterMix.findRate(of: row, using: technique) else { return nil }
            return EncounterArea.TechniqueOption(technique: mapped, ratePercent: rate, leadLevel: WildEncounterMix.findLeadLevel(at: row, for: technique))
        }
        self.init(id: row.placeIdentifier, area: row.area, method: row.method, condition: row.condition, ratePercent: row.ratePercent, techniques: techniques)
    }
}
