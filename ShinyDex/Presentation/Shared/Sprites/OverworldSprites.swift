import UIKit

struct OverworldSheet {
    let image: CGImage
    let stepFrames: [Int]
    let forwardFrame: Int
    var idleFrames = [Int]()
    var ballRaisingFrames = [Int]()
    var heldBallCenters = [Int: CGPoint]()
    var heldBallSide = 6
    var rodTips = [Int: CGPoint]()

    var frameCount: Int {
        return image.width / image.height
    }

    var frameSizeInPixels: CGSize {
        return CGSize(width: image.height, height: image.height)
    }

    func makeContentsRect(ofFrame frame: Int) -> CGRect {
        let width = 1 / CGFloat(frameCount)
        return CGRect(x: CGFloat(frame) * width, y: 0, width: width, height: 1)
    }

    func makeSilhouette() -> OverworldSheet {
        let size = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return self }
        context.clip(to: size, mask: image)
        context.setFillColor(UIColor.white.cgColor)
        context.fill(size)
        guard let silhouette = context.makeImage() else { return self }
        return OverworldSheet(image: silhouette, stepFrames: stepFrames, forwardFrame: forwardFrame, idleFrames: idleFrames, ballRaisingFrames: ballRaisingFrames,
                              heldBallCenters: heldBallCenters, heldBallSide: heldBallSide)
    }

    func makeFrameImage(ofFrame frame: Int) -> UIImage? {
        let side = image.height
        return image.cropping(to: CGRect(x: frame * side, y: 0, width: side, height: side)).map { UIImage(cgImage: $0) }
    }

    func findHeadTop(ofFrame frame: Int, width: Int, minimumCoverage: Int) -> CGPoint {
        let side = image.height
        let fallback = CGPoint(x: CGFloat(side) / 2, y: 0)
        guard let cropped = image.cropping(to: CGRect(x: frame * side, y: 0, width: side, height: side)),
              let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return fallback }
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let data = context.data?.assumingMemoryBound(to: UInt8.self) else { return fallback }
        let isOpaque = { (row: Int, column: Int) in data[row * side * 4 + column * 4 + 3] > 0 }
        let columns = (0..<side).filter { column in (0..<side).contains { isOpaque($0, column) } }
        guard let left = columns.first, let right = columns.last else { return fallback }
        let center = (left + right) / 2
        let window = max(center - width / 2, 0)...min(center + width / 2, side - 1)
        let row = (0..<side).first { row in window.filter { isOpaque(row, $0) }.count >= minimumCoverage } ?? 0
        return CGPoint(x: CGFloat(left + right + 1) / 2, y: CGFloat(row))
    }
}

enum OverworldSprites {
    static func makeCompanionSheet(number: Int, formId: String?, gender: Gender?) -> OverworldSheet? {
        return makeFollowerSheet(named: "follower", number: number, formId: formId, gender: gender)
    }

    static func makeRegularCompanionSheet(number: Int, formId: String?, gender: Gender?) -> OverworldSheet? {
        return makeFollowerSheet(named: "follower-regular", number: number, formId: formId, gender: gender)
    }

    fileprivate static func makeFollowerSheet(named prefix: String, number: Int, formId: String?, gender: Gender?) -> OverworldSheet? {
        let dexNumber = number + 1
        let candidates = [
            formId.map { "\(prefix)-\(dexNumber)-\($0)" },
            gender == .female ? "\(prefix)-\(dexNumber)-female" : nil,
            "\(prefix)-\(dexNumber)"
        ].compactMap { $0 }
        guard let image = candidates.lazy.compactMap({ UIImage(named: $0)?.cgImage }).first else { return nil }
        return OverworldSheet(image: image, stepFrames: [0, 1], forwardFrame: 2, idleFrames: [2, 3])
    }

    static func makePlayerSheet(game: Games, isFemale: Bool) -> OverworldSheet? {
        guard let style = findPlayerStyle(of: game), let image = UIImage(named: "player-\(style)-\(isFemale ? "female" : "male")")?.cgImage else { return nil }
        let sheet = OverworldSheet(image: image, stepFrames: [0, 1, 2, 3], forwardFrame: 4)
        let ballRaisingFrames = [5, 6]
        guard sheet.frameCount > ballRaisingFrames.last! else { return sheet }
        let heldBall = heldBallSpots["\(style)-\(isFemale ? "female" : "male")"]
        return OverworldSheet(image: image, stepFrames: sheet.stepFrames, forwardFrame: sheet.forwardFrame, ballRaisingFrames: ballRaisingFrames,
                              heldBallCenters: heldBall?.centers ?? [:], heldBallSide: heldBall?.side ?? 6)
    }

    static func makeFishingPlayerSheet(game: Games, isFemale: Bool) -> OverworldSheet? {
        let name = findPlayerStyle(of: game).map { "\($0)-\(isFemale ? "female" : "male")" }
        guard let name = name, let image = UIImage(named: "player-\(name)-fishing")?.cgImage, let tips = fishingRodTips[name] else { return nil }
        return OverworldSheet(image: image, stepFrames: [0, 1, 2, 3], forwardFrame: 2, rodTips: [2: tips.raised, 3: tips.lineOut])
    }

    static func makeSurfingPlayerSheet(game: Games, isFemale: Bool) -> OverworldSheet? {
        let name = findPlayerStyle(of: game).map { "\($0)-\(isFemale ? "female" : "male")" }
        guard let name = name, let image = UIImage(named: "player-\(name)-surfing")?.cgImage else { return nil }
        return OverworldSheet(image: image, stepFrames: [0], forwardFrame: 0)
    }

    static func makeRockSmashRockSheet(game: Games) -> OverworldSheet? {
        let rock: String?
        switch findPlayerStyle(of: game) {
        case "rubysapphire", "emerald": rock = "emerald"
        case "diamondpearl", "platinum": rock = "platinum"
        case let style: rock = style
        }
        guard let rock = rock, let image = UIImage(named: "rock-smash-\(rock)")?.cgImage else { return nil }
        return OverworldSheet(image: image, stepFrames: [0], forwardFrame: 0)
    }

    static func findHeadbuttTree(in art: SceneryArt) -> UIImage? {
        return art.treesAreBuildings ? UIImage(named: "tree-heartgoldsoulsilver") : art.trees.first ?? UIImage(named: "tree-heartgoldsoulsilver")
    }

    fileprivate static let fishingRodTips: [String: (raised: CGPoint, lineOut: CGPoint)] = [
        "heartgoldsoulsilver-male": (CGPoint(x: 30, y: 12), CGPoint(x: 31, y: 21)),
        "heartgoldsoulsilver-female": (CGPoint(x: 29, y: 12), CGPoint(x: 30, y: 21)),
        "diamondpearl-male": (CGPoint(x: 30, y: 12), CGPoint(x: 31, y: 21)),
        "diamondpearl-female": (CGPoint(x: 30, y: 12), CGPoint(x: 31, y: 21)),
        "platinum-male": (CGPoint(x: 28, y: 12), CGPoint(x: 29, y: 21)),
        "platinum-female": (CGPoint(x: 28, y: 12), CGPoint(x: 29, y: 21)),
        "rubysapphire-male": (CGPoint(x: 26, y: 10), CGPoint(x: 28, y: 21)),
        "rubysapphire-female": (CGPoint(x: 26, y: 10), CGPoint(x: 28, y: 21)),
        "emerald-male": (CGPoint(x: 26, y: 10), CGPoint(x: 28, y: 21)),
        "emerald-female": (CGPoint(x: 26, y: 10), CGPoint(x: 28, y: 21)),
        "fireredleafgreen-male": (CGPoint(x: 26, y: 11), CGPoint(x: 28, y: 22)),
        "fireredleafgreen-female": (CGPoint(x: 26, y: 11), CGPoint(x: 28, y: 22))
    ]

    fileprivate static let heldBallSpots: [String: (centers: [Int: CGPoint], side: Int)] = [
        "emerald-female": ([5: CGPoint(x: 8.5, y: 18.5), 6: CGPoint(x: 7.5, y: 18.5)], 7),
        "emerald-male": ([5: CGPoint(x: 8.5, y: 20), 6: CGPoint(x: 7.5, y: 19)], 7),
        "rubysapphire-female": ([5: CGPoint(x: 8.5, y: 18.5), 6: CGPoint(x: 7.5, y: 18.5)], 7),
        "rubysapphire-male": ([5: CGPoint(x: 8.5, y: 20), 6: CGPoint(x: 7.5, y: 19)], 7),
        "fireredleafgreen-female": ([6: CGPoint(x: 9.5, y: 18)], 4),
        "fireredleafgreen-male": ([5: CGPoint(x: 20.5, y: 22), 6: CGPoint(x: 21.5, y: 19)], 4),
        "heartgoldsoulsilver-female": ([5: CGPoint(x: 7.5, y: 16.5), 6: CGPoint(x: 5.5, y: 16)], 5),
        "heartgoldsoulsilver-male": ([5: CGPoint(x: 24, y: 16), 6: CGPoint(x: 23, y: 11)], 6),
        "platinum-female": ([5: CGPoint(x: 23.5, y: 16), 6: CGPoint(x: 26, y: 16)], 6),
        "platinum-male": ([5: CGPoint(x: 24.5, y: 16), 6: CGPoint(x: 23.5, y: 11)], 6)
    ]

    enum Weather: String, CaseIterable {
        case clear
        case snow
        case leaves
        case rain
        case fireflies
        case ash
        case sandstorm
        case fog
        case sunshine

        var title: String {
            switch self {
            case .clear: return "Clear"
            case .snow: return "Snow"
            case .leaves: return "Falling Leaves"
            case .rain: return "Rain"
            case .fireflies: return "Fireflies"
            case .ash: return "Ash"
            case .sandstorm: return "Sandstorm"
            case .fog: return "Fog"
            case .sunshine: return "Sunshine"
            }
        }
    }

    enum Scenery: String, CaseIterable {
        case forest
        case fall = "ecruteak"
        case snow
        case route
        case meadow
        case lakeside
        case bridge
        case beach
        case desert
        case cave
        case town
        case city
        case lab
        case gameCorner = "gamecorner"
        case briefcase
        case tour
        case none

        var title: String {
            switch self {
            case .forest: return "Forest"
            case .fall: return "Fall"
            case .snow: return "Snow"
            case .route: return "Route"
            case .meadow: return "Meadow"
            case .lakeside: return "Lakeside"
            case .bridge: return "Bridge"
            case .beach: return "Beach"
            case .desert: return "Desert"
            case .cave: return "Cave"
            case .town: return "Town"
            case .city: return "City"
            case .lab: return "Elm's Lab"
            case .gameCorner: return "Game Corner"
            case .briefcase: return "Rowan's Briefcase"
            case .tour: return "Tour"
            case .none: return "None"
            }
        }

        fileprivate var artName: String {
            return self == .fall ? "fall" : rawValue
        }

        fileprivate func makeSurfingArt() -> SceneryArt {
            var art = makeArt()
            let image = { (name: String) in UIImage(named: name) }
            art.backdropParallax = 1
            art.backdropDrift = 0
            art.backdropBottomEdge = nil
            art.backdropBottomEdgeFrames = []
            art.pathTopEdge = nil
            art.pathEdgeProps = []
            art.belowPathFlows = false
            switch self {
            case .lakeside:
                art.path = image("scenery-lake-deep")
                art.belowPath = image("scenery-lake-deep")
                art.belowPathRows = 2
            case .beach:
                art.path = image("scenery-beach-sea")
                art.belowPath = image("scenery-beach-sea")
                art.belowPathRows = 2
            case .bridge:
                art.path = image("scenery-lake-deep")
                art.pathBottomEdge = image("scenery-edge-logs-top")
                art.belowPath = image("scenery-bridge-logs")
                art.belowPathRows = 4
            default:
                break
            }
            return art
        }

        fileprivate func makeArt() -> SceneryArt {
            let image = { (name: String) in UIImage(named: name) }
            let images = { (names: [String]) in names.compactMap { UIImage(named: $0) } }
            let grass = image("scenery-route-ground")
            var art = SceneryArt()
            switch self {
            case .forest:
                art.trees = images(["tree-forest"])
                art.treesAreDense = true
                art.backdrop = image("scenery-forest-ground")
                art.backdropRows = 1
                art.backdropScatter = images(["scenery-forest-sprigs"])
                art.backdropScatterChance = 4
                art.path = image("scenery-forest-road")
                art.pathTopEdge = image("scenery-edge-forest-top")
                art.pathBottomEdge = image("scenery-edge-forest-bottom")
                art.belowPath = image("scenery-forest-ground")
                art.belowPathRows = 1
                art.weather = .fireflies
            case .none:
                break
            case .tour, .fall:
                art.backdrop = grass
                art.backdropRows = 1
                art.belowPath = grass
                art.belowPathRows = 1
                if self == .fall {
                    art.trees = images(["tree-ecruteak-gold", "tree-ecruteak-gold", "tree-ecruteak-red"])
                    art.path = image("scenery-road-ecruteak")
                    art.pathTopEdge = image("scenery-edge-ecruteak-top")
                    art.pathBottomEdge = image("scenery-edge-ecruteak-bottom")
                    art.weather = .leaves
                }
                else {
                    art.path = image("scenery-road-dirt")
                    art.pathTopEdge = image("scenery-edge-dirt-top")
                    art.pathBottomEdge = image("scenery-edge-dirt-bottom")
                }
            case .town:
                art.trees = images(["scenery-town-teal", "scenery-town-pink", "scenery-town-purple", "scenery-town-brown", "scenery-town-green",
                                    "scenery-town-red", "scenery-town-thatch", "scenery-town-center", "scenery-town-mart"])
                art.treesAreBuildings = true
                art.treeSpacing = 14
                art.treeDepthSteps = [0, 8, 15]
                art.treeWobble = 0
                art.farTrees = images(["tree-heartgoldsoulsilver"])
                art.treeRowsBehindBuildings = 3
                art.backdrop = grass
                art.backdropRows = 2
                art.path = image("scenery-road-dirt")
                art.pathTopEdge = image("scenery-edge-dirt-top")
                art.pathBottomEdge = image("scenery-edge-dirt-bottom")
                art.belowPath = grass
                art.belowPathRows = 1
            case .city:
                art.trees = images(["scenery-city-goldenrod-department-store", "scenery-city-saffron-house-orange", "scenery-city-flower-shop",
                                    "scenery-city-goldenrod-game-corner", "scenery-city-saffron-flat-yellow", "scenery-city-celadon-department-store", "scenery-town-center",
                                    "scenery-city-magnet-train-station", "scenery-city-saffron-house-green", "scenery-city-celadon-mansion", "scenery-city-bike-shop",
                                    "scenery-city-saffron-house-pink", "scenery-city-celadon-game-corner", "scenery-town-mart",
                                    "scenery-city-dojo", "scenery-city-saffron-flat-green"])
                art.treesAreBuildings = true
                art.treeSpacing = 10
                art.treeDepthSteps = [0, 4, 2]
                art.treeWobble = 0
                art.farTrees = images(["tree-heartgoldsoulsilver"])
                art.backdrop = image("scenery-city-paving")
                art.backdropRows = 1
                art.path = image("scenery-city-road")
                art.pathTopEdge = image("scenery-edge-city-top")
                art.pathBottomEdge = image("scenery-edge-city-bottom")
                art.belowPath = image("scenery-city-paving")
                art.belowPathRows = 1
            case .lab:
                art.room = image("scenery-room-lab")
                art.roomPlayerFeet = CGPoint(x: 64, y: 174)
                art.giftSpot = CGPoint(x: 56, y: -109)
            case .gameCorner:
                art.room = image("scenery-room-gamecorner")
                art.roomPlayerFeet = CGPoint(x: 100, y: 74)
                art.giftSpot = CGPoint(x: -8, y: -34)
                art.giftVerb = "bought"
            case .briefcase:
                art = Scenery.route.makeArt()
                art.giftProp = image("scenery-briefcase")
                art.giftPropFeet = CGPoint(x: 16, y: 28)
                art.giftSpot = CGPoint(x: 28, y: -14)
            case .snow:
                art.trees = images(["tree-platinum-snowy", "tree-platinum-snowcovered"])
                art.backdrop = image("scenery-snow-ground")
                art.backdropRows = 2
                art.path = image("scenery-snow-ground")
                art.pathTopEdge = image("scenery-edge-snowbank")
                art.belowPath = image("scenery-snow-ground")
                art.belowPathRows = 4
                art.pathEdgeProps = images(["scenery-snow-clump", "scenery-snow-clump-small"])
                art.weather = .snow
            case .route:
                art.trees = images(["tree-heartgoldsoulsilver"])
                art.backdrop = image("scenery-route-tallgrass")
                art.backdropRows = 3
                art.backdropTop = image("scenery-route-tallgrass-top")
                art.path = image("scenery-road-dirt")
                art.pathTopEdge = image("scenery-edge-route-top")
                art.pathBottomEdge = image("scenery-edge-dirt-bottom")
                art.belowPath = grass
                art.belowPathRows = 1
            case .meadow:
                art.trees = images(["tree-heartgoldsoulsilver"])
                art.backdrop = grass
                art.backdropRows = 3
                art.backdropScatter = images(["scenery-meadow-flower-orange", "scenery-meadow-flower-white", "scenery-meadow-flower-orange", "scenery-meadow-flower-white", "scenery-grass-sprigs"])
                art.backdropScatterChance = 2
                art.path = image("scenery-road-dirt")
                art.pathTopEdge = image("scenery-edge-dirt-top")
                art.pathBottomEdge = image("scenery-edge-dirt-bottom")
                art.belowPath = grass
                art.belowPathRows = 1
            case .lakeside:
                art.backdrop = image("scenery-lake-deep")
                art.backdropRows = 3
                art.backdropParallax = 0.6
                art.backdropDrift = 3
                art.backdropSparkle = image("scenery-lake-deep-sparkle")
                art.backdropScatter = images(["scenery-lake-lilies"])
                art.backdropScatterChance = 6
                art.backdropBottomEdgeFrames = images((0..<4).map { "scenery-lake-shoreline-\($0)" })
                art.path = grass
                art.pathEdgeProps = images(["scenery-grass-sprigs"])
                art.belowPath = grass
                art.belowPathRows = 1
            case .bridge:
                art.backdrop = image("scenery-lake-deep")
                art.backdropRows = 3
                art.backdropParallax = 0.6
                art.backdropDrift = 3
                art.backdropSparkle = image("scenery-lake-deep-sparkle")
                art.backdropScatter = images(["scenery-bridge-rock"])
                art.backdropScatterChance = 12
                art.backdropScatterDrifts = false
                art.path = image("scenery-bridge-logs")
                art.pathTopEdge = image("scenery-edge-logs-top")
                art.pathBottomEdge = image("scenery-edge-logs-bottom")
                art.belowPath = image("scenery-lake-deep")
                art.belowPathRows = 2
                art.belowPathFlows = true
            case .beach:
                art.backdrop = image("scenery-beach-sea")
                art.backdropRows = 3
                art.backdropBottomEdgeFrames = images((0..<4).map { "scenery-edge-shore-\($0)" })
                art.backdropPropsLift = 30
                art.backdropParallax = 0.6
                art.backdropDrift = 6
                art.backdropSparkle = image("scenery-beach-sparkle")
                art.backdropProps = images(["scenery-beach-rock"])
                art.path = image("scenery-beach-sand")
                art.pathEdgeProps = images(["scenery-beach-grass"])
                art.belowPath = image("scenery-beach-sand")
                art.belowPathRows = 2
            case .desert:
                let sand = image("scenery-road-dirt")
                art.backdrop = sand
                art.backdropRows = 3
                art.backdropProps = [PixelSprites.cactus, PixelSprites.cactus, PixelSprites.desertRock]
                art.backdropScatter = [PixelSprites.desertPebbles, PixelSprites.dryTuft]
                art.backdropScatterChance = 3
                art.path = sand
                art.pathEdgeProps = [PixelSprites.smallCactus, PixelSprites.dryTuft]
                art.belowPath = sand
                art.belowPathRows = 2
                art.weather = .sandstorm
            case .cave:
                art.backdrop = image("scenery-cave-wall")
                art.backdropRows = 6
                art.backdropTop = image("scenery-cave-wall-top")
                art.backdropProps = images(["scenery-cave-shrub"])
                art.shadesBackdropBase = true
                art.path = image("scenery-cave-floor")
                art.pathTopEdge = image("scenery-edge-cave-top")
                art.pathBottomEdge = image("scenery-edge-cave-ledge")
                art.belowPath = image("scenery-cave-water")
                art.belowPathRows = 2
            }
            return art
        }
    }

    struct SceneryArt {
        var trees = [UIImage]()
        var treesAreDense = false
        var treesAreBuildings = false
        var treeSpacing: CGFloat? = nil
        var treeDepthSteps: [CGFloat] = [0, -4, -8, -2, -10, -6]
        var farTreeDepthSteps: [CGFloat] = [0, -5, -10, -3, -8]
        var treeWobble = 4
        var farTrees = [UIImage]()
        var treeRowsBehindBuildings = 1
        var backdrop: UIImage? = nil
        var backdropRows = 0
        var backdropTop: UIImage? = nil
        var backdropParallax: CGFloat = 1
        var backdropDrift: CGFloat = 0
        var backdropSparkle: UIImage? = nil
        var backdropProps = [UIImage]()
        var backdropScatter = [UIImage]()
        var backdropScatterChance = 1
        var backdropScatterDrifts = true
        var fadesBackdropTop = false
        var shadesBackdropBase = false
        var backdropBottomRow: UIImage? = nil
        var backdropBottomEdge: UIImage? = nil
        var backdropBottomEdgeFrames = [UIImage]()
        var backdropPropsLift: CGFloat = 0
        var path: UIImage? = nil
        var pathTopEdge: UIImage? = nil
        var pathBottomEdge: UIImage? = nil
        var pathEdgeProps = [UIImage]()
        var belowPath: UIImage? = nil
        var belowPathRows = 0
        var belowPathFlows = false
        var weather = Weather.clear
        var entrance = SceneryEntranceArt()
        var room: UIImage? = nil
        var roomPlayerFeet = CGPoint.zero
        var giftProp: UIImage? = nil
        var giftPropFeet = CGPoint.zero
        var giftSpot: CGPoint? = nil
        var giftVerb = "received"
    }

    struct SceneryEntranceArt {
        var upper: UIImage? = nil
        var path: UIImage? = nil
        var lower: UIImage? = nil

        init() {}

        init(from previous: Scenery, to next: Scenery) {
            let name = "scenery-entrance-\(previous.artName)-\(next.artName)"
            upper = UIImage(named: "\(name)-upper")
            path = UIImage(named: "\(name)-path")
            lower = UIImage(named: "\(name)-lower")
        }
    }

    fileprivate static let tourOrder: [Scenery] = [.town, .route, .meadow, .forest, .fall, .lakeside, .bridge, .beach, .cave, .snow]

    static func findSceneries(for game: Games) -> [Scenery] {
        switch findPlayerStyle(of: game) {
        case "heartgoldsoulsilver": return [.forest, .town, .city, .fall, .snow, .route, .meadow, .lakeside, .bridge, .beach, .desert, .cave, .tour, .none]
        case "diamondpearl", "platinum": return [.snow, .town, .city, .fall, .route, .meadow, .forest, .lakeside, .bridge, .beach, .desert, .cave, .tour, .none]
        case "rubysapphire", "emerald", "fireredleafgreen": return [.forest, .town, .city, .route, .meadow, .lakeside, .bridge, .beach, .desert, .cave, .fall, .snow, .tour, .none]
        default: return []
        }
    }

    static let fishingSceneries: [Scenery] = [.lakeside, .bridge, .beach]

    static let surfingSceneries = fishingSceneries

    static func makeSurfingSceneryArt(game: Games, scenery: Scenery) -> SceneryArt {
        guard findSceneries(for: game).contains(scenery), surfingSceneries.contains(scenery) else { return makeSceneryArt(game: game, scenery: scenery) }
        return scenery.makeSurfingArt()
    }

    static let giftSceneries: [Scenery] = [.lab, .gameCorner, .briefcase]

    static func findDefaultGiftScenery(for game: Games, giftArea: String?) -> Scenery {
        if let giftArea = giftArea, giftArea.contains("Game Corner") || giftArea.contains("Prize Corner") {
            return .gameCorner
        }
        return findPlayerStyle(of: game).map { ["diamondpearl", "platinum"].contains($0) } == true ? .briefcase : .lab
    }

    static func findCatchSceneries(for game: Games) -> [Scenery] {
        return findSceneries(for: game).filter { $0 != .tour }
    }

    static func makeSceneryArt(game: Games, scenery: Scenery) -> SceneryArt {
        guard findSceneries(for: game).contains(scenery) || giftSceneries.contains(scenery) else { return SceneryArt() }
        return scenery.makeArt()
    }

    static func makeSceneryArts(game: Games, scenery: Scenery) -> [SceneryArt] {
        guard scenery == .tour else { return [makeSceneryArt(game: game, scenery: scenery)] }
        let sceneries = findTourSceneries(for: game)
        return sceneries.enumerated().map { index, scenery in
            var art = scenery.makeArt()
            if index > 0 {
                art.entrance = SceneryEntranceArt(from: sceneries[index - 1], to: scenery)
            }
            return art
        }
    }

    static func findTourSceneries(for game: Games) -> [Scenery] {
        let available = findSceneries(for: game)
        return tourOrder.filter { available.contains($0) }
    }

    fileprivate static func findPlayerStyle(of game: Games) -> String? {
        switch game {
        case .Ruby, .Sapphire: return "rubysapphire"
        case .Emerald: return "emerald"
        case .FireRed, .LeafGreen: return "fireredleafgreen"
        case .Diamond, .Pearl: return "diamondpearl"
        case .Platinum: return "platinum"
        case .Heartgold, .SoulSilver: return "heartgoldsoulsilver"
        default: return nil
        }
    }
}

final class OverworldSpriteView: UIView {
    let sheet: OverworldSheet

    init(sheet: OverworldSheet) {
        self.sheet = sheet
        super.init(frame: .zero)
        layer.contents = sheet.image
        layer.magnificationFilter = .nearest
        layer.contentsGravity = .resize
        showFrame(sheet.forwardFrame)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showFrame(_ frame: Int) {
        layer.contentsRect = sheet.makeContentsRect(ofFrame: frame)
    }
}
