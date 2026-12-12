import UIKit

extension LivesHereGround {
    var title: String {
        switch self {
        case .plains: return "Plains"
        case .meadow: return "Meadow"
        case .forestFloor: return "Forest Floor"
        case .sand: return "Sand"
        case .desert: return "Desert"
        case .snow: return "Snow"
        case .volcanicAsh: return "Volcanic Ash"
        case .caveFloor: return "Cave Floor"
        case .paving: return "Paving"
        }
    }
}

struct LivesHereGroundArt {
    struct PropRow {
        var props = [UIImage]()
        var spacingInPixels: ClosedRange<CGFloat> = 18...34
    }

    let tile: UIImage?
    var topStrip: UIImage?
    var bottomStrip: UIImage?
    var topRow = PropRow()
    var bottomRow = PropRow()
    var topBandInPixels: CGFloat = 14
    var bottomBandInPixels: CGFloat = 14

    init(tile: UIImage?, topStrip: UIImage? = nil, bottomStrip: UIImage? = nil, topRow: PropRow = PropRow(), bottomRow: PropRow = PropRow()) {
        self.tile = tile
        self.topStrip = topStrip
        self.bottomStrip = bottomStrip
        self.topRow = topRow
        self.bottomRow = bottomRow
        topBandInPixels = max(topStrip?.size.height ?? 0, LivesHereGroundArt.findTallestVisibleHeight(of: topRow.props, cappedAt: Self.tallestTopBand), Self.thinnestBand)
        bottomBandInPixels = max(bottomStrip?.size.height ?? 0, LivesHereGroundArt.findTallestVisibleHeight(of: bottomRow.props, cappedAt: .infinity), Self.thinnestBand)
    }

    fileprivate static let thinnestBand: CGFloat = 8
    fileprivate static let tallestTopBand: CGFloat = 36

    fileprivate static func findTallestVisibleHeight(of props: [UIImage], cappedAt cap: CGFloat) -> CGFloat {
        return min(props.map { $0.size.height }.max() ?? 0, cap)
    }

    // MARK: Layers

    func makeGroundColor(pixelScale: CGFloat) -> CGColor? {
        return tile.map { UIColor(patternImage: $0.scaledCrisply(by: pixelScale)).cgColor }
    }

    func makeEdgeLayers(width: CGFloat, height: CGFloat, pixelScale: CGFloat) -> [CALayer] {
        var generator = SeededGenerator(seed: UInt64(width.rounded()))
        var layers = [CALayer]()
        let topLine = topBandInPixels * pixelScale
        let bottomLine = height - bottomBandInPixels * pixelScale
        if let strip = topStrip {
            layers.append(makeStripLayer(strip, frame: CGRect(x: 0, y: 0, width: width, height: strip.size.height * pixelScale), pixelScale: pixelScale))
        }
        if let strip = bottomStrip {
            let stripHeight = strip.size.height * pixelScale
            layers.append(makeStripLayer(strip, frame: CGRect(x: 0, y: height - stripHeight, width: width, height: stripHeight), pixelScale: pixelScale))
        }
        layers += makePropLayers(topRow, width: width, pixelScale: pixelScale, using: &generator) { _, _ in topLine }
        layers += makePropLayers(bottomRow, width: width, pixelScale: pixelScale, using: &generator) { propHeight, generator in
            CGFloat.random(in: min(bottomLine + propHeight, height)...height, using: &generator)
        }
        return layers
    }

    fileprivate func makeStripLayer(_ strip: UIImage, frame: CGRect, pixelScale: CGFloat) -> CALayer {
        let layer = CALayer()
        layer.frame = frame
        layer.backgroundColor = UIColor(patternImage: strip.scaledCrisply(by: pixelScale)).cgColor
        layer.zPosition = frame.minY
        return layer
    }

    fileprivate func makePropLayers(_ row: PropRow, width: CGFloat, pixelScale: CGFloat, using generator: inout SeededGenerator,
                                    findBottom: (CGFloat, inout SeededGenerator) -> CGFloat) -> [CALayer] {
        guard !row.props.isEmpty else { return [] }
        var layers = [CALayer]()
        var x = CGFloat.random(in: 0...row.spacingInPixels.lowerBound, using: &generator) * pixelScale
        while x < width {
            let image = row.props[Int.random(in: 0..<row.props.count, using: &generator)]
            let size = CGSize(width: image.size.width * pixelScale, height: image.size.height * pixelScale)
            let bottom = findBottom(size.height, &generator).rounded()
            let layer = CALayer()
            layer.contents = image.cgImage
            layer.magnificationFilter = .nearest
            layer.contentsGravity = .resize
            layer.frame = CGRect(x: (x - size.width / 2).rounded(), y: bottom - size.height, width: size.width, height: size.height)
            layer.zPosition = bottom
            layers.append(layer)
            x += CGFloat.random(in: row.spacingInPixels, using: &generator) * pixelScale
        }
        return layers
    }

    // MARK: Grounds

    static func make(for ground: LivesHereGround) -> LivesHereGroundArt {
        switch ground {
        case .plains:
            return LivesHereGroundArt(tile: UIImage(named: "scenery-route-ground"),
                                      topRow: PropRow(props: images("scenery-route-tallgrass-top", "scenery-grass-sprigs", "scenery-grass-sprigs"), spacingInPixels: 14...30),
                                      bottomRow: PropRow(props: images("scenery-grass-sprigs"), spacingInPixels: 20...40))
        case .meadow:
            let flowers = images("scenery-meadow-flower-orange", "scenery-meadow-flower-white", "scenery-grass-sprigs")
            return LivesHereGroundArt(tile: UIImage(named: "scenery-route-ground"),
                                      topRow: PropRow(props: flowers, spacingInPixels: 10...18),
                                      bottomRow: PropRow(props: flowers, spacingInPixels: 10...20))
        case .forestFloor:
            return LivesHereGroundArt(tile: UIImage(named: "scenery-forest-road"),
                                      topRow: PropRow(props: images("tree-forest"), spacingInPixels: 26...34),
                                      bottomRow: PropRow(props: images("scenery-forest-sprigs", "scenery-forest-sprigs") + [PixelSprites.mossyRock], spacingInPixels: 16...30))
        case .sand:
            return LivesHereGroundArt(tile: UIImage(named: "scenery-beach-sand"),
                                      topRow: PropRow(props: images("scenery-beach-grass", "scenery-beach-grass") + [PixelSprites.rock], spacingInPixels: 18...34),
                                      bottomRow: PropRow(props: [PixelSprites.shell, PixelSprites.starfish, PixelSprites.spiralShell], spacingInPixels: 20...40))
        case .desert:
            return LivesHereGroundArt(tile: UIImage(named: "scenery-road-dirt"),
                                      topRow: PropRow(props: [PixelSprites.cactus, PixelSprites.cactus, PixelSprites.desertRock], spacingInPixels: 22...40),
                                      bottomRow: PropRow(props: [PixelSprites.smallCactus, PixelSprites.desertPebbles, PixelSprites.dryTuft], spacingInPixels: 20...40))
        case .snow:
            return LivesHereGroundArt(tile: UIImage(named: "scenery-snow-ground"),
                                      topRow: PropRow(props: images("scenery-snow-clump", "scenery-snow-clump-small") + [PixelSprites.rock], spacingInPixels: 18...34),
                                      bottomRow: PropRow(props: images("scenery-snow-clump", "scenery-snow-clump-small"), spacingInPixels: 20...40))
        case .volcanicAsh:
            return LivesHereGroundArt(tile: UIImage(named: "scenery-route-ground")?.coveredInAsh(),
                                      topRow: PropRow(props: images("scenery-route-tallgrass-top").compactMap { $0.coveredInAsh() } + [PixelSprites.volcanicRock], spacingInPixels: 14...28),
                                      bottomRow: PropRow(props: [PixelSprites.volcanicRock, PixelSprites.ashPebbles], spacingInPixels: 22...42))
        case .caveFloor:
            return LivesHereGroundArt(tile: UIImage(named: "scenery-cave-floor"),
                                      topStrip: UIImage(named: "scenery-cave-wall-top"),
                                      bottomRow: PropRow(props: [PixelSprites.stalagmite, PixelSprites.smallStalagmite, PixelSprites.caveRock], spacingInPixels: 18...36))
        case .paving:
            return LivesHereGroundArt(tile: UIImage(named: "scenery-road-ecruteak"),
                                      topStrip: UIImage(named: "scenery-edge-ecruteak-top"),
                                      bottomStrip: UIImage(named: "scenery-edge-ecruteak-bottom"),
                                      topRow: PropRow(props: images("scenery-meadow-flower-orange", "scenery-meadow-flower-white"), spacingInPixels: 40...70))
        }
    }

    fileprivate static func images(_ names: String...) -> [UIImage] {
        return names.compactMap { UIImage(named: $0) }
    }
}

// MARK: Preview

extension LivesHereGroundArt {
    func makePreview(side: CGFloat, pixelScale: CGFloat) -> UIImage {
        let size = CGSize(width: side, height: side)
        return UIGraphicsImageRenderer(size: size).image { context in
            let cgContext = context.cgContext
            if let ground = makeGroundColor(pixelScale: pixelScale) {
                cgContext.setFillColor(ground)
                cgContext.fill(CGRect(origin: .zero, size: size))
            }
            let previewWidth = side
            for layer in makeEdgeLayers(width: previewWidth, height: side, pixelScale: pixelScale).sorted(by: { $0.zPosition < $1.zPosition }) {
                cgContext.saveGState()
                cgContext.translateBy(x: layer.frame.minX, y: layer.frame.minY)
                layer.bounds = CGRect(origin: .zero, size: layer.frame.size)
                cgContext.interpolationQuality = .none
                layer.render(in: cgContext)
                cgContext.restoreGState()
            }
        }
    }
}

// MARK: Pixel sprites

enum PixelSprites {
    static let rock = make([
        "....kkkk....",
        "..kkwwllkk..",
        ".kwwlllllldk",
        "kwlllllllddk",
        "kllllllldddk",
        "klllllldddk.",
        ".kkdddddkk..",
        "...kkkkk....",
    ], palette: ["k": 0x3A3A44, "w": 0xE2E2EA, "l": 0xAEAEB8, "d": 0x72727E])

    static let mossyRock = make([
        "....gggg....",
        "..kgGGGgkk..",
        ".kgGllllldk.",
        "kwlllllllddk",
        "kllllllldddk",
        ".kkdddddkkk.",
        "...kkkkk....",
    ], palette: ["k": 0x2C2E30, "w": 0xC6C6CC, "l": 0x8E9096, "d": 0x5C5E64, "g": 0x2F6B3A, "G": 0x4F9A52])

    static let volcanicRock = make([
        "....kkkk....",
        "..kkaallkk..",
        ".kaallllldk.",
        "kaalllllllddk",
        "klllllllddddk",
        ".kkddddddkkk.",
        "...kkkkkk....",
    ], palette: ["k": 0x231F22, "a": 0xB4AEAE, "l": 0x5C5357, "d": 0x3E373A])

    static let ashPebbles = make([
        "........kk..",
        ".kk....kalk.",
        "kalk...kldk.",
        "kldk.....kk.",
        ".kk..kk.....",
        ".....kak....",
        ".....kk.....",
    ], palette: ["k": 0x231F22, "a": 0xB4AEAE, "l": 0x5C5357, "d": 0x3E373A])

    static let caveRock = make([
        "...kkkkk...",
        ".kkwlllldk.",
        "kwllllllddk",
        "kllllllddddk",
        ".kkdddddkkk.",
        "...kkkkk....",
    ], palette: ["k": 0x26232A, "w": 0xA89EA4, "l": 0x766C74, "d": 0x4E464E])

    static let stalagmite = make([
        ".....k.....",
        "....kwk....",
        "....kwdk...",
        "...kwldk...",
        "...kwldk...",
        "...kwlldk..",
        "..kwllldk..",
        "..kwllldk..",
        "..kwlllddk.",
        ".kwllllddk.",
        ".kwllllddk.",
        "kwlllllddddk",
        ".kkkkkkkkkk.",
    ], palette: ["k": 0x26232A, "w": 0xB2A8AC, "l": 0x857A82, "d": 0x574E56])

    static let smallStalagmite = make([
        "...k...",
        "..kwk..",
        "..kwdk.",
        ".kwldk.",
        ".kwlddk",
        "kwllddk",
        ".kkkkk.",
    ], palette: ["k": 0x26232A, "w": 0xB2A8AC, "l": 0x857A82, "d": 0x574E56])

    static let cactus = make([
        "....kk......",
        "...kgGk.....",
        "...kgGk.....",
        "...kgGk.kk..",
        ".kkkgGkkgGk.",
        "kgGkgGkkgGk.",
        "kgGkgGkkgGk.",
        "kgGkgGggGGk.",
        "kgGggGkkkk..",
        ".kkkgGk.....",
        "...kgGk.....",
        "...kgdk.....",
        "..kddddk....",
        "...kkkk.....",
    ], palette: ["k": 0x1E3A1E, "g": 0x4E9A48, "G": 0x8ACC6A, "d": 0x9A7A4A])

    static let smallCactus = make([
        "..kk..",
        ".kgGk.",
        "kkgGkk",
        "kGgGgk",
        ".kgGk.",
        ".kgdk.",
        "kddddk",
        ".kkkk.",
    ], palette: ["k": 0x1E3A1E, "g": 0x4E9A48, "G": 0x8ACC6A, "d": 0x9A7A4A])

    static let desertRock = make([
        "...kkkkk...",
        ".kkwwllldk.",
        "kwwllllllddk",
        "klllllllddddk",
        ".kkddddddkkk.",
        "...kkkkkk....",
    ], palette: ["k": 0x5A3A22, "w": 0xE8C49A, "l": 0xC4945E, "d": 0x94683E])

    static let desertPebbles = make([
        "......kk..",
        ".kk..klwk.",
        "kwlk..kk..",
        ".kk.......",
    ], palette: ["k": 0x5A3A22, "w": 0xE8C49A, "l": 0xC4945E])

    static let dryTuft = make([
        "y..y..y",
        ".y.y.y.",
        "..yyy..",
        ".ddddd.",
    ], palette: ["y": 0xC8A858, "d": 0x8A6A3A])

    static let shell = make([
        "..kkk..",
        ".kwpwk.",
        "kwpwpwk",
        "kpwpwpk",
        ".kpwpk.",
        "..kdk..",
    ], palette: ["k": 0x9A5A58, "w": 0xFFF2EA, "p": 0xF4B6AC, "d": 0xD48A84])

    static let spiralShell = make([
        "...kk...",
        "..kwwk..",
        ".kwyywk.",
        "kwyddywk",
        "kyywwyyk",
        ".kyyyyk.",
        "..kkkk..",
    ], palette: ["k": 0x8A6A3A, "w": 0xFFF6E2, "y": 0xF2D296, "d": 0xC79A52])

    static let starfish = make([
        "...k...",
        "..kok..",
        "kkoyokk",
        "koyyyok",
        ".koyok.",
        "kok.kok",
        "kk...kk",
    ], palette: ["k": 0x9A4422, "o": 0xF08A52, "y": 0xF8C27A])

    static func make(_ rows: [String], palette: [Character: UInt32]) -> UIImage {
        let width = rows.map { $0.count }.max() ?? 0
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: rows.count), format: format).image { context in
            for (y, row) in rows.enumerated() {
                for (x, pixel) in row.enumerated() {
                    guard let hex = palette[pixel] else { continue }
                    UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1).setFill()
                    context.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
    }
}

fileprivate struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58476D1CE4E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D049BB133111EB
        return mixed ^ (mixed >> 31)
    }
}

fileprivate extension UIImage {
    func scaledCrisply(by factor: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        let target = CGSize(width: size.width * factor, height: size.height * factor)
        return UIGraphicsImageRenderer(size: target, format: format).image { context in
            context.cgContext.interpolationQuality = .none
            draw(in: CGRect(origin: .zero, size: target))
        }
    }

    func coveredInAsh() -> UIImage? {
        guard let input = CIImage(image: self),
              let filter = CIFilter(name: "CIColorMonochrome", parameters: [kCIInputImageKey: input,
                                                                         kCIInputColorKey: CIColor(red: 0.66, green: 0.63, blue: 0.62),
                                                                         kCIInputIntensityKey: 1]),
              let output = filter.outputImage,
              let cgImage = CIContext().createCGImage(output, from: input.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: scale, orientation: imageOrientation)
    }
}

extension OverworldSprites.Weather {
    init(livesHereWeather: LivesHereWeather) {
        switch livesHereWeather {
        case .auto, .clear: self = .clear
        case .sunshine: self = .sunshine
        case .rain: self = .rain
        case .snow: self = .snow
        case .leaves: self = .leaves
        case .fireflies: self = .fireflies
        case .ash: self = .ash
        case .sandstorm: self = .sandstorm
        case .fog: self = .fog
        }
    }
}

extension LivesHereWeather {
    fileprivate static let previewMoment: CFTimeInterval = 2.5
    fileprivate static let previewAreaFactor: CGFloat = 3

    var title: String {
        return self == .auto ? "Auto" : OverworldSprites.Weather(livesHereWeather: self).title
    }

    func makePreview(over ground: LivesHereGround, at time: LivesHereTimeOfDay, side: CGFloat, pixelScale: CGFloat) -> UIImage {
        let groundPreview = time.makePreview(over: ground, side: side, pixelScale: pixelScale)
        let areaSide = side * Self.previewAreaFactor
        let weatherView = PlaybackWeatherView(frame: CGRect(x: 0, y: 0, width: areaSide, height: areaSide))
        weatherView.weather = OverworldSprites.Weather(livesHereWeather: resolve(on: ground, at: time))
        weatherView.pixelScale = pixelScale
        weatherView.elapsed = Self.previewMoment
        weatherView.groundTop = areaSide * 0.35
        weatherView.groundBottom = areaSide * 0.75
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            groundPreview.draw(at: .zero)
            weatherView.layer.render(in: context.cgContext)
        }
    }
}

extension LivesHereTimeOfDay {
    var title: String {
        switch self {
        case .auto: return "Auto"
        case .dawn: return "Dawn"
        case .day: return "Day"
        case .dusk: return "Dusk"
        case .night: return "Night"
        }
    }

    func resolveNow() -> LivesHereTimeOfDay {
        return resolve(atHour: Calendar.current.component(.hour, from: Date()))
    }

    var tint: UIColor? {
        switch self {
        case .auto, .day: return nil
        case .dawn: return UIColor(netHex: 0xFF9A7A).withAlphaComponent(0.16)
        case .dusk: return UIColor(netHex: 0xB0508A).withAlphaComponent(0.24)
        case .night: return UIColor(netHex: 0x101848).withAlphaComponent(0.46)
        }
    }

    func makePreview(over ground: LivesHereGround, side: CGFloat, pixelScale: CGFloat) -> UIImage {
        let groundPreview = LivesHereGroundArt.make(for: ground).makePreview(side: side, pixelScale: pixelScale)
        guard let tint = resolveNow().tint else { return groundPreview }
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            groundPreview.draw(at: .zero)
            tint.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side), blendMode: .normal)
        }
    }
}
