import UIKit

extension SafariArea {
    var title: String {
        switch self {
        case .plains: return "Plains"
        case .meadow: return "Meadow"
        case .savannah: return "Savannah"
        case .peak: return "Peak"
        case .rockyBeach: return "Rocky Beach"
        case .wetland: return "Wetland"
        case .forest: return "Forest"
        case .swamp: return "Swamp"
        case .marshland: return "Marshland"
        case .wasteland: return "Wasteland"
        case .mountain: return "Mountain"
        case .desert: return "Desert"
        }
    }
}

extension SafariObjectType {
    var title: String {
        switch self {
        case .plains: return "Plains"
        case .forest: return "Forest"
        case .peak: return "Peak"
        case .water: return "Waterside"
        }
    }
}

extension SafariObject {
    var title: String {
        switch self {
        case .shrubbery: return "Shrubbery"
        case .redFlower: return "Red Flowers"
        case .whiteFlower: return "White Flowers"
        case .tree: return "Tree"
        case .stump: return "Stump"
        case .branches: return "Branches"
        case .smallRock: return "Small Rock"
        case .bigRock: return "Big Rock"
        case .mossyRock: return "Mossy Rock"
        case .puddle: return "Puddle"
        case .fountain: return "Fountain"
        case .waterHole: return "Water Hole"
        }
    }

    var image: UIImage? {
        let name: String
        switch self {
        case .shrubbery: name = "shrubbery"
        case .redFlower: name = "red-flower"
        case .whiteFlower: name = "white-flower"
        case .tree: name = "tree"
        case .stump: name = "stump"
        case .branches: name = "branches"
        case .smallRock: name = "small-rock"
        case .bigRock: name = "big-rock"
        case .mossyRock: name = "mossy-rock"
        case .puddle: name = "puddle"
        case .fountain: name = "fountain"
        case .waterHole: name = "water-hole"
        }
        return UIImage(named: "safari-object-\(name)")
    }

    var sizeText: String {
        return tileSide == 1 ? "Takes 1 tile" : "Takes \(tileSide)×\(tileSide) tiles"
    }
}

extension SafariObjectType {
    func makeObjectStrip(height: CGFloat, font: UIFont) -> NSAttributedString {
        let strip = NSMutableAttributedString()
        for (index, object) in objects.enumerated() {
            guard let image = object.image else { continue }
            if index > 0 {
                strip.append(NSAttributedString(string: "  "))
            }
            let attachment = NSTextAttachment(image: image)
            let width = image.size.width / image.size.height * height
            attachment.bounds = CGRect(x: 0, y: (font.capHeight - height) / 2, width: width, height: height)
            strip.append(NSAttributedString(attachment: attachment))
        }
        return strip
    }
}

extension SafariTimeOfDay {
    var title: String {
        switch self {
        case .morning: return "Morning"
        case .day: return "Day"
        case .night: return "Night"
        }
    }
}

extension SafariEncounterMethod {
    var title: String {
        switch self {
        case .walking: return "Walking"
        case .surfing: return "Surfing"
        case .oldRod: return "Old Rod"
        case .goodRod: return "Good Rod"
        case .superRod: return "Super Rod"
        }
    }

    var shortTitle: String {
        switch self {
        case .walking: return "Walk"
        case .surfing: return "Surf"
        case .oldRod: return "Old"
        case .goodRod: return "Good"
        case .superRod: return "Super"
        }
    }
}

extension SafariEncounterRow {
    var levelText: String {
        return minLevel == maxLevel ? "Lv. \(minLevel)" : "Lv. \(minLevel)–\(maxLevel)"
    }
}

extension SafariLockedBonus {
    var requirementText: String {
        return requirements.map { requirement in
            let missing = max(requirement.objectsNeeded - requirement.currentObjects, 0)
            let progress = requirement.isMet ? "done" : (missing == 1 ? "1 more object" : "\(missing) more objects")
            return "\(requirement.type.title) \(requirement.currentPoints)/\(requirement.points) · \(progress)"
        }.joined(separator: "\n")
    }
}

extension SafariLeadAbility {
    var title: String {
        switch self {
        case .none: return "Other ability"
        case .magnetPull: return "Magnet Pull"
        case .staticCharge: return "Static"
        case .higherLevels: return "Hustle, Pressure or Vital Spirit"
        case .skipsWeakerPokemon: return "Intimidate or Keen Eye"
        case .doublesEncounters: return "Illuminate, Arena Trap or No Guard"
        case .halvesEncounters: return "Stench, White Smoke or Quick Feet"
        case .doublesBites: return "Suction Cups or Sticky Hold"
        }
    }

    var effect: String {
        switch self {
        case .none: return "No effect on Safari encounters"
        case .magnetPull: return "Half of all encounters go to Steel types"
        case .staticCharge: return "Half of all encounters go to Electric types"
        case .higherLevels: return "When walking, half of encounters move to the highest level of that Pokémon"
        case .skipsWeakerPokemon: return "Pokémon 5 or more levels lower are skipped half the time"
        case .doublesEncounters: return "Twice as many encounters when walking or surfing"
        case .halvesEncounters: return "Half as many encounters when walking or surfing"
        case .doublesBites: return "Twice as many bites when fishing"
        }
    }

    var shortTitle: String {
        switch self {
        case .none: return "None"
        case .magnetPull: return "Magnet Pull"
        case .staticCharge: return "Static"
        case .higherLevels: return "Pressure"
        case .skipsWeakerPokemon: return "Intimidate"
        case .doublesEncounters: return "Illuminate"
        case .halvesEncounters: return "Stench"
        case .doublesBites: return "Suction Cups"
        }
    }
}

enum SafariPercentText {
    static func format(_ percent: Double) -> String {
        let rounded = (percent * 10).rounded() / 10
        return rounded == rounded.rounded() ? "\(Int(rounded))%" : String(format: "%.1f%%", rounded)
    }

    static func describePace(_ relativeSpeed: Double) -> String? {
        guard abs(relativeSpeed - 1) > 0.0005 else { return nil }
        guard relativeSpeed > 0 else { return "No encounters at all" }
        let pace = format(relativeSpeed * 100)
        if relativeSpeed < 1 {
            return "Encounters at \(pace) of the usual pace, about \(String(format: "%.1f", 1 / relativeSpeed))× the steps each"
        }
        return "Encounters at \(pace) of the usual pace"
    }
}

extension SafariEncounterRow {
    var percentText: String {
        return isBlocked ? "–" : SafariPercentText.format(percent)
    }

    var changeText: String? {
        if isBlocked {
            return "Blocked by Repel"
        }
        guard abs(percent - basePercent) >= 0.05 else { return nil }
        return "\(percent > basePercent ? "↑" : "↓") from \(SafariPercentText.format(basePercent))"
    }
}

extension SafariRepelOption {
    var title: String {
        return "Lv. \(level) · \(SafariPercentText.format(relativeSpeed * 100)) pace"
    }

    var leftoverText: String {
        var names = [String]()
        var percents = [String: Double]()
        for row in remaining {
            if percents[row.name] == nil {
                names.append(row.name)
            }
            percents[row.name, default: 0] += row.percent
        }
        let ordered = names.sorted { (percents[$0] ?? 0) > (percents[$1] ?? 0) }
        return ordered.map { "\($0) \(SafariPercentText.format(percents[$0] ?? 0))" }.joined(separator: " · ")
    }
}
