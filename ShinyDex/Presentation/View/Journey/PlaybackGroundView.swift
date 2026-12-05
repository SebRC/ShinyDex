import UIKit

final class PlaybackGroundView: UIView {
    fileprivate static let tileSize: CGFloat = 16
    fileprivate static let tuftSize: CGFloat = 3
    fileprivate static let farTreeParallax: CGFloat = 0.5
    fileprivate static let farTreeRise: CGFloat = 10
    fileprivate static let farTreeAlpha: CGFloat = 0.45
    fileprivate static let denseFarTreeAlpha: CGFloat = 0.7
    fileprivate static let denseFarTreeRise: CGFloat = 20
    fileprivate static let denseTreeShadeAlpha: CGFloat = 0.5

    fileprivate static let spriteTreeOverlap: CGFloat = 15
    fileprivate static let spriteTreeRootDepth: CGFloat = 2
    fileprivate static let treeRootsInBackdrop: CGFloat = 26
    fileprivate static let buildingFootingInBackdrop: CGFloat = 11
    fileprivate static let treesBehindBuildingsRootsInBackdrop: CGFloat = 10
    fileprivate static let treesBehindBuildingsDepthSteps: [CGFloat] = [0, -2, -3, -1]
    fileprivate static let groundUnderTreesBehindBuildings: CGFloat = 12
    fileprivate static let backTreeRowRise: CGFloat = 14
    fileprivate static let backTreeRowStagger: CGFloat = 9
    fileprivate static let artEdgeFade = Spacing.large
    fileprivate static let edgeFrameDuration: CFTimeInterval = 0.35

    var pixelScale: CGFloat = 1
    var pathTop: CGFloat = 0
    var pathBottom: CGFloat = 0
    var artTop: CGFloat = 0
    var artBottom = CGFloat.greatestFiniteMagnitude
    var scrollDistance: CGFloat = 0
    var elapsed: CFTimeInterval = 0
    var sceneries = [OverworldSprites.SceneryArt()]
    var sceneryLength: CGFloat = 0
    fileprivate var art = OverworldSprites.SceneryArt()
    fileprivate var buildingSpan: Range<CGFloat> = -CGFloat.infinity..<CGFloat.infinity
    fileprivate var scenerySpan: Range<CGFloat> = -CGFloat.infinity..<CGFloat.infinity

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), pathBottom > pathTop else { return }
        context.interpolationQuality = .none
        context.saveGState()
        context.clip(to: CGRect(x: bounds.minX, y: artTop, width: bounds.width, height: max(min(artBottom, bounds.maxY) - artTop, 0)))
        drawSceneries(in: context)
        context.restoreGState()
        drawArtEdgeFades(in: context)
    }

    fileprivate func drawSceneries(in context: CGContext) {
        for index in sceneries.indices {
            let span = findSpan(of: index)
            guard isVisible(span) else { continue }
            art = sceneries[index]
            guard art.farTrees.isEmpty else { continue }
            drawFarTreeRow(in: context, groundLine: findTreeLine(), span: span)
        }
        for index in sceneries.indices {
            let span = findSpan(of: index)
            guard isVisible(span) else { continue }
            art = sceneries[index]
            buildingSpan = findBuildingSpan(of: index)
            scenerySpan = span
            drawScenery(in: context, span: span)
        }
        for index in sceneries.indices.dropFirst() {
            drawEntrance(sceneries[index].entrance, at: findSceneryStart(of: index))
        }
    }

    fileprivate func drawArtEdgeFades(in context: CGContext) {
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: [Color.background.cgColor, Color.background.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) else { return }
        let fade = PlaybackGroundView.artEdgeFade
        if artTop > bounds.minY {
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: artTop), end: CGPoint(x: 0, y: artTop + fade), options: [])
        }
        if artBottom < bounds.maxY {
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: artBottom), end: CGPoint(x: 0, y: artBottom - fade), options: [])
        }
    }

    func findArtHeightAbovePath() -> CGFloat {
        let current = art
        defer { art = current }
        return sceneries.map { scenery -> CGFloat in
            art = scenery
            let tallestTree = (art.trees + art.farTrees).map { findDrawnSize(of: $0).height }.max() ?? 0
            let farRise = (art.treesAreDense ? PlaybackGroundView.denseFarTreeRise : PlaybackGroundView.farTreeRise) * pixelScale
            let treeTop = tallestTree > 0 ? pathTop - findTreeLine() + tallestTree + farRise : 0
            return max(treeTop, findBackdropHeight())
        }.max() ?? 0
    }

    func findWeatherTransition() -> (from: OverworldSprites.Weather, to: OverworldSprites.Weather, progress: CGFloat) {
        guard let first = sceneries.first else { return (.clear, .clear, 1) }
        guard sceneries.count > 1, sceneryLength > 0, bounds.width > 0 else { return (first.weather, first.weather, 1) }
        let distanceToRightEdge = scrollDistance + bounds.width
        let index = min(max(Int((distanceToRightEdge / sceneryLength).rounded(.down)), 0), sceneries.count - 1)
        let progress = min(max((distanceToRightEdge - CGFloat(index) * sceneryLength) / bounds.width, 0), 1)
        return (sceneries[max(index - 1, 0)].weather, sceneries[index].weather, progress)
    }

    // MARK: Spans

    fileprivate func findSpan(of index: Int) -> Range<CGFloat> {
        return findSceneryStart(of: index)..<findSceneryStart(of: index + 1)
    }

    fileprivate func findSceneryStart(of index: Int) -> CGFloat {
        guard index > 0 else { return -.infinity }
        guard index < sceneries.count, sceneryLength > 0 else { return .infinity }
        return snap(CGFloat(index) * sceneryLength - scrollDistance)
    }

    fileprivate func findBuildingSpan(of index: Int) -> Range<CGFloat> {
        let span = findSpan(of: index)
        let leftCover = index > 0 ? findEntranceHalfWidth(sceneries[index].entrance) : 0
        let rightCover = index + 1 < sceneries.count ? findEntranceHalfWidth(sceneries[index + 1].entrance) : 0
        let left = span.lowerBound + leftCover
        return left..<max(span.upperBound - rightCover, left)
    }

    fileprivate func findEntranceHalfWidth(_ entrance: OverworldSprites.SceneryEntranceArt) -> CGFloat {
        return [entrance.upper, entrance.lower].compactMap { $0.map { findDrawnSize(of: $0).width / 2 } }.max() ?? 0
    }

    func findScrollCenteringBuildings() -> CGFloat {
        guard sceneries.count == 1, let scenery = sceneries.first, scenery.treesAreBuildings else { return 0 }
        let widest = (scenery.trees.map { $0.size.width * $0.scale }.max() ?? 0) * pixelScale
        let step = widest + (scenery.treeSpacing ?? -PlaybackGroundView.spriteTreeOverlap) * pixelScale
        guard step > 0 else { return 0 }
        let offset = (widest / 2 - bounds.midX).truncatingRemainder(dividingBy: step)
        return snap(offset < 0 ? offset + step : offset)
    }

    fileprivate func isVisible(_ span: Range<CGFloat>) -> Bool {
        return span.upperBound > 0 && span.lowerBound < bounds.width
    }

    fileprivate func clip(_ context: CGContext, to span: Range<CGFloat>, draw: () -> Void) {
        let left = max(span.lowerBound, -1)
        let right = min(span.upperBound, bounds.width + 1)
        context.saveGState()
        context.clip(to: CGRect(x: left, y: bounds.minY, width: right - left, height: bounds.height))
        draw()
        context.restoreGState()
    }

    // MARK: Entrances

    fileprivate func drawEntrance(_ entrance: OverworldSprites.SceneryEntranceArt, at seam: CGFloat) {
        if let upper = entrance.upper {
            let size = findDrawnSize(of: upper)
            drawEntrancePiece(upper, in: CGRect(x: seam - size.width / 2, y: pathTop - size.height, width: size.width, height: size.height))
        }
        if let path = entrance.path {
            let size = findDrawnSize(of: path)
            drawTiles(path, in: CGRect(x: seam - size.width / 2, y: pathTop, width: size.width, height: pathBottom - pathTop), offset: size.width / 2 - seam, alignsToBottom: true)
        }
        if let lower = entrance.lower {
            let size = findDrawnSize(of: lower)
            drawEntrancePiece(lower, in: CGRect(x: seam - size.width / 2, y: pathBottom, width: size.width, height: size.height))
        }
    }

    fileprivate func drawEntrancePiece(_ piece: UIImage, in rect: CGRect) {
        guard rect.maxX > 0, rect.minX < bounds.width else { return }
        piece.draw(in: CGRect(x: snap(rect.minX), y: snap(rect.minY), width: rect.width, height: rect.height))
    }

    fileprivate func snap(_ value: CGFloat) -> CGFloat {
        let deviceScale = max(traitCollection.displayScale, 1)
        return (value * deviceScale).rounded() / deviceScale
    }

    fileprivate func findDrawnSize(of image: UIImage) -> CGSize {
        return CGSize(width: image.size.width * image.scale * pixelScale, height: image.size.height * image.scale * pixelScale)
    }

    // MARK: Scenery

    fileprivate func findTreeLine() -> CGFloat {
        return findGroundLine(rootsInBackdrop: art.treesAreBuildings ? PlaybackGroundView.buildingFootingInBackdrop : PlaybackGroundView.treeRootsInBackdrop)
    }

    fileprivate func findGroundLine(rootsInBackdrop: CGFloat) -> CGFloat {
        let line = max(pixelScale.rounded(), 1)
        return pathTop - findBackdropHeight() + (art.backdrop == nil ? line : rootsInBackdrop * pixelScale)
    }

    fileprivate func drawScenery(in context: CGContext, span: Range<CGFloat>) {
        clip(context, to: span) { drawBackdrop(in: context) }
        drawTreesBehindBuildings(in: context, span: span)
        drawNearTreeRow(in: context, groundLine: findTreeLine(), span: span)
        clip(context, to: span) { drawGround(in: context) }
    }

    fileprivate func drawGround(in context: CGContext) {
        let tile = PlaybackGroundView.tileSize * pixelScale
        let line = max(pixelScale.rounded(), 1)
        drawBackdropBottomEdge()
        if let path = art.path {
            drawTiles(path, in: CGRect(x: 0, y: pathTop, width: bounds.width, height: pathBottom - pathTop), offset: scrollDistance)
            drawBelowPath(in: context)
            drawStrip(art.pathTopEdge, centeredOn: pathTop, offset: scrollDistance)
            drawStrip(art.pathBottomEdge, centeredOn: pathBottom, offset: scrollDistance)
            drawBackdropProps(in: context, line: line)
            drawPathEdgeProps(in: context)
            return
        }
        drawBackdropProps(in: context, line: line)
        Color.surface.setFill()
        context.fill(CGRect(x: 0, y: pathTop, width: bounds.width, height: pathBottom - pathTop))
        Color.separator.setFill()
        context.fill(CGRect(x: 0, y: pathTop, width: bounds.width, height: line))
        context.fill(CGRect(x: 0, y: pathBottom - line, width: bounds.width, height: line))

        let firstTile = Int((scrollDistance / tile).rounded(.down))
        let lastTile = firstTile + Int((bounds.width / tile).rounded(.up)) + 1
        for worldTile in firstTile...lastTile {
            let x = snap(CGFloat(worldTile) * tile - scrollDistance)
            Color.surfaceRaised.setFill()
            context.fill(CGRect(x: x, y: pathTop + line, width: line, height: pathBottom - pathTop - line * 2))
            let pattern = (worldTile &* 2654435761) & 0xFFFF
            if art.trees.isEmpty && art.backdrop == nil && pattern % 3 == 0 {
                drawTuft(in: context, at: CGPoint(x: x + tile / 2, y: pathTop - tile / 2))
            }
            if pattern % 5 == 1 {
                drawTuft(in: context, at: CGPoint(x: x + tile / 3, y: pathBottom + tile / 2))
            }
        }
    }

    fileprivate func drawFarTreeRow(in context: CGContext, groundLine: CGFloat, span: Range<CGFloat>) {
        let farRise = art.treesAreDense ? PlaybackGroundView.denseFarTreeRise : PlaybackGroundView.farTreeRise
        drawSpriteTreeRow(art.trees, in: context, scroll: scrollDistance * PlaybackGroundView.farTreeParallax,
                          bottom: groundLine - farRise * pixelScale, alpha: art.treesAreDense ? PlaybackGroundView.denseFarTreeAlpha : PlaybackGroundView.farTreeAlpha,
                          seed: 7, spacing: -PlaybackGroundView.spriteTreeOverlap, span: span,
                          depthSteps: art.farTreeDepthSteps, wobble: art.treeWobble)
    }

    fileprivate func drawTreesBehindBuildings(in context: CGContext, span: Range<CGFloat>) {
        guard !art.farTrees.isEmpty else { return }
        if let backdrop = art.backdrop {
            let height = PlaybackGroundView.groundUnderTreesBehindBuildings * pixelScale
            let groundUnderTrees = CGRect(x: 0, y: pathTop - findBackdropHeight() - height, width: bounds.width, height: height)
            clip(context, to: span) { drawTiles(backdrop, in: groundUnderTrees, offset: scrollDistance * art.backdropParallax, alignsToBottom: true) }
        }
        let frontRowBottom = findGroundLine(rootsInBackdrop: PlaybackGroundView.treesBehindBuildingsRootsInBackdrop)
        for row in (0..<art.treeRowsBehindBuildings).reversed() {
            let rowOffset = CGFloat(row)
            drawSpriteTreeRow(art.farTrees, in: context, scroll: scrollDistance + rowOffset * PlaybackGroundView.backTreeRowStagger * pixelScale,
                              bottom: frontRowBottom - rowOffset * PlaybackGroundView.backTreeRowRise * pixelScale, alpha: 1,
                              seed: 7 + row * 5, spacing: -PlaybackGroundView.spriteTreeOverlap, staysInSpan: true, span: span,
                              depthSteps: PlaybackGroundView.treesBehindBuildingsDepthSteps, wobble: art.treeWobble)
        }
    }

    fileprivate func drawNearTreeRow(in context: CGContext, groundLine: CGFloat, span: Range<CGFloat>) {
        drawSpriteTreeRow(art.trees, in: context, scroll: scrollDistance, bottom: groundLine, alpha: 1, seed: 0,
                          spacing: art.treeSpacing ?? -PlaybackGroundView.spriteTreeOverlap,
                          keepsWhole: art.treesAreBuildings, staysInSpan: true, span: span, depthSteps: art.treeDepthSteps, wobble: art.treeWobble)
    }

    fileprivate func findBackdropHeight() -> CGFloat {
        guard let backdrop = art.backdrop else { return 0 }
        return backdrop.size.height * backdrop.scale * pixelScale * CGFloat(art.backdropRows)
    }

    // MARK: Backdrop

    fileprivate func drawBackdrop(in context: CGContext) {
        guard let backdrop = art.backdrop, art.backdropRows > 0 else { return }
        let tile = backdrop.size.height * backdrop.scale * pixelScale
        let band = CGRect(x: 0, y: pathTop - tile * CGFloat(art.backdropRows), width: bounds.width, height: tile * CGFloat(art.backdropRows))
        let offset = scrollDistance * art.backdropParallax + art.backdropDrift * pixelScale * CGFloat(elapsed)
        drawTiles(backdrop, in: band, offset: offset)
        defer { drawScatter(in: band, tile: tile, offset: art.backdropScatterDrifts ? offset : scrollDistance * art.backdropParallax, context: context) }
        if let bottomRow = art.backdropBottomRow {
            let rowHeight = bottomRow.size.height * bottomRow.scale * pixelScale
            drawTiles(bottomRow, in: CGRect(x: 0, y: band.maxY - rowHeight, width: bounds.width, height: rowHeight), offset: offset)
        }
        if art.treesAreDense, let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                                        colors: [Color.background.withAlphaComponent(PlaybackGroundView.denseTreeShadeAlpha).cgColor,
                                                                 Color.background.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) {
            context.saveGState()
            context.clip(to: band)
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: band.minY), end: CGPoint(x: 0, y: band.minY + band.height * 0.6), options: [])
            context.restoreGState()
        }
        if art.shadesBackdropBase, let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                                             colors: [Color.background.withAlphaComponent(0).cgColor, Color.background.withAlphaComponent(0.55).cgColor] as CFArray,
                                                             locations: [0, 1]) {
            context.saveGState()
            context.clip(to: band)
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: band.maxY - band.height * 0.35), end: CGPoint(x: 0, y: band.maxY), options: [])
            context.restoreGState()
        }
        if let top = art.backdropTop {
            let edgeHeight = top.size.height * top.scale * pixelScale
            drawTiles(top, in: CGRect(x: 0, y: band.minY - edgeHeight / 2, width: bounds.width, height: edgeHeight), offset: offset)
        }
        if art.fadesBackdropTop, let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                                           colors: [Color.background.cgColor, Color.background.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) {
            context.saveGState()
            context.clip(to: band)
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: band.minY), end: CGPoint(x: 0, y: band.minY + band.height * 0.7), options: [])
            context.restoreGState()
        }
        guard let sparkle = art.backdropSparkle else { return }
        let first = Int((offset / tile).rounded(.down))
        for column in first...(first + Int((bounds.width / tile).rounded(.up)) + 1) {
            for row in 0..<(art.backdropBottomRow == nil ? art.backdropRows : art.backdropRows - 1) {
                let pattern = ((column &* 31 &+ row) &* 2654435761) & 0xFFFF
                let phase = CGFloat(pattern % 628) / 100
                let alpha = max(sin(CGFloat(elapsed) * 2 + phase), 0)
                guard alpha > 0.05 else { continue }
                let x = snap(CGFloat(column) * tile - offset)
                sparkle.draw(in: CGRect(x: x, y: band.minY + CGFloat(row) * tile, width: tile, height: tile), blendMode: .normal, alpha: alpha)
            }
        }
    }

    fileprivate func drawScatter(in band: CGRect, tile: CGFloat, offset: CGFloat, context: CGContext) {
        guard !art.backdropScatter.isEmpty else { return }
        context.saveGState()
        context.clip(to: band)
        let rows = art.backdropBottomRow == nil ? art.backdropRows : art.backdropRows - 1
        let first = Int((offset / tile).rounded(.down)) - 1
        for column in first...(first + Int((bounds.width / tile).rounded(.up)) + 2) {
            for row in 0..<rows {
                let pattern = PlaybackGroundView.mix(column &* 73_856_093 ^ row &* 19_349_663)
                guard pattern % art.backdropScatterChance == 0 else { continue }
                let image = art.backdropScatter[(pattern >> 9) % art.backdropScatter.count]
                let size = CGSize(width: image.size.width * image.scale * pixelScale, height: image.size.height * image.scale * pixelScale)
                let jitter = CGPoint(x: CGFloat((pattern >> 3) % 7) - 3, y: CGFloat((pattern >> 6) % 5) - 2)
                let x = snap(CGFloat(column) * tile - offset + jitter.x * pixelScale)
                let centeredY = band.minY + CGFloat(row) * tile + (tile - size.height) / 2 + jitter.y * pixelScale
                let y = snap(min(max(centeredY, band.minY), band.maxY - size.height))
                image.draw(in: CGRect(x: x, y: y, width: size.width, height: size.height))
            }
        }
        context.restoreGState()
    }

    fileprivate static func mix(_ seed: Int) -> Int {
        var value = UInt32(truncatingIfNeeded: seed)
        value = (value ^ (value >> 16)) &* 0x45D9_F3B
        value = (value ^ (value >> 16)) &* 0x45D9_F3B
        return Int(value ^ (value >> 16)) & 0xFFFF
    }

    fileprivate func drawBackdropBottomEdge() {
        guard let edge = findBackdropBottomEdge() else { return }
        let height = edge.size.height * edge.scale * pixelScale
        drawTiles(edge, in: CGRect(x: 0, y: pathTop - height + pixelScale, width: bounds.width, height: height), offset: scrollDistance)
    }

    fileprivate func findBackdropBottomEdge() -> UIImage? {
        guard !art.backdropBottomEdgeFrames.isEmpty else { return art.backdropBottomEdge }
        let frame = Int(elapsed / PlaybackGroundView.edgeFrameDuration) % art.backdropBottomEdgeFrames.count
        return art.backdropBottomEdgeFrames[frame]
    }

    fileprivate func drawStrip(_ strip: UIImage?, centeredOn y: CGFloat, offset: CGFloat) {
        guard let strip = strip else { return }
        let height = strip.size.height * strip.scale * pixelScale
        drawTiles(strip, in: CGRect(x: 0, y: snap(y - height / 2), width: bounds.width, height: height), offset: offset)
    }

    fileprivate func drawBackdropProps(in context: CGContext, line: CGFloat) {
        guard !art.backdropProps.isEmpty, let backdrop = art.backdrop else { return }
        let tile = backdrop.size.width * backdrop.scale * pixelScale
        let scroll = scrollDistance
        let step = tile * 1.5
        let first = Int((scroll / step).rounded(.down)) - 1
        for slot in first...(first + Int((bounds.width / step).rounded(.up)) + 2) {
            let pattern = (slot &* 2246822519) & 0xFFFF
            guard pattern % 3 == 0 else { continue }
            let prop = art.backdropProps[(pattern >> 9) % art.backdropProps.count]
            let size = CGSize(width: prop.size.width * prop.scale * pixelScale, height: prop.size.height * prop.scale * pixelScale)
            let x = snap(CGFloat(slot) * step - scroll + CGFloat(pattern % 7) * pixelScale)
            guard x >= scenerySpan.lowerBound && x + size.width <= scenerySpan.upperBound else { continue }
            prop.draw(in: CGRect(x: x, y: pathTop + line - art.backdropPropsLift * pixelScale - size.height, width: size.width, height: size.height))
        }
    }

    fileprivate func drawBelowPath(in context: CGContext) {
        guard let water = art.belowPath, art.belowPathRows > 0 else { return }
        let tile = water.size.height * water.scale * pixelScale
        let offset = art.belowPathFlows ? scrollDistance * art.backdropParallax + art.backdropDrift * pixelScale * CGFloat(elapsed) : scrollDistance
        drawTiles(water, in: CGRect(x: 0, y: pathBottom, width: bounds.width, height: tile * CGFloat(art.belowPathRows)), offset: offset)
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: [Color.background.withAlphaComponent(0).cgColor, Color.background.cgColor] as CFArray, locations: [0, 1]) {
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: pathBottom), end: CGPoint(x: 0, y: pathBottom + tile * CGFloat(art.belowPathRows)), options: [])
        }
    }

    fileprivate func drawPathEdgeProps(in context: CGContext) {
        guard !art.pathEdgeProps.isEmpty else { return }
        let tile = PlaybackGroundView.tileSize * pixelScale
        let first = Int((scrollDistance / tile).rounded(.down))
        for slot in first...(first + Int((bounds.width / tile).rounded(.up)) + 1) {
            let pattern = (slot &* 3266489917) & 0xFFFF
            guard pattern % 4 == 0 else { continue }
            let prop = art.pathEdgeProps[(pattern >> 9) % art.pathEdgeProps.count]
            let size = CGSize(width: prop.size.width * prop.scale * pixelScale, height: prop.size.height * prop.scale * pixelScale)
            let x = snap(CGFloat(slot) * tile - scrollDistance)
            let y = (pattern & 1) == 0 ? pathTop : pathBottom - size.height
            prop.draw(in: CGRect(x: x, y: y, width: size.width, height: size.height))
        }
    }

    fileprivate func drawTiles(_ image: UIImage, in rect: CGRect, offset: CGFloat, alignsToBottom: Bool = false) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let size = CGSize(width: image.size.width * image.scale * pixelScale, height: image.size.height * image.scale * pixelScale)
        guard size.width > 0, size.height > 0 else { return }
        context.saveGState()
        context.clip(to: rect)
        let startX = -(offset.truncatingRemainder(dividingBy: size.width) + size.width).truncatingRemainder(dividingBy: size.width)
        var y = alignsToBottom ? rect.maxY - (rect.height / size.height).rounded(.up) * size.height : rect.minY
        while y < rect.maxY {
            var x = snap(startX)
            while x < rect.maxX {
                image.draw(in: CGRect(x: x, y: y, width: size.width, height: size.height))
                x += size.width
            }
            y += size.height
        }
        context.restoreGState()
    }

    // MARK: Trees

    fileprivate func drawSpriteTreeRow(_ trees: [UIImage], in context: CGContext, scroll: CGFloat, bottom: CGFloat, alpha: CGFloat, seed: Int,
                                       spacing: CGFloat, keepsWhole: Bool = false, staysInSpan: Bool = false, span: Range<CGFloat>, depthSteps: [CGFloat] = [0], wobble: Int = 0) {
        guard !trees.isEmpty else { return }
        let widest = trees.map { $0.size.width * $0.scale }.max() ?? 0
        let step = (widest + spacing) * pixelScale
        guard step > 0 else { return }
        let first = Int((scroll / step).rounded(.down)) - 1
        let last = first + Int((bounds.width / step).rounded(.up)) + 2
        context.interpolationQuality = .none
        var placements = [(tree: UIImage, frame: CGRect)]()
        for slot in first...last {
            let pattern = ((slot &+ seed) &* 2654435761) & 0xFFFF
            let tree = trees[(pattern >> 9) % trees.count]
            let size = CGSize(width: tree.size.width * tree.scale * pixelScale, height: tree.size.height * tree.scale * pixelScale)
            let shift = CGFloat(PlaybackGroundView.mix(slot &* 31 &+ seed) % (wobble * 2 + 1) - wobble) * pixelScale
            let x = snap(CGFloat(slot) * step - scroll + (widest * pixelScale - size.width) / 2 + shift)
            let allowedSpan = keepsWhole ? buildingSpan : span
            let fits = keepsWhole || staysInSpan ? x >= allowedSpan.lowerBound && x + size.width <= allowedSpan.upperBound : span.contains(x + size.width / 2)
            guard fits else { continue }
            let depth = depthSteps[PlaybackGroundView.mix(slot &+ seed) % max(depthSteps.count, 1)]
            let y = bottom + (PlaybackGroundView.spriteTreeRootDepth + depth) * pixelScale - size.height
            placements.append((tree, CGRect(x: x, y: y, width: size.width, height: size.height)))
        }
        for placement in placements.sorted(by: { ($0.frame.maxY, $0.frame.minX) < ($1.frame.maxY, $1.frame.minX) }) {
            placement.tree.draw(in: placement.frame, blendMode: .normal, alpha: alpha)
        }
    }

    fileprivate func drawTuft(in context: CGContext, at point: CGPoint) {
        let pixel = pixelScale
        let size = PlaybackGroundView.tuftSize * pixel
        Color.separator.setFill()
        context.fill(CGRect(x: point.x - size, y: point.y - size, width: pixel, height: size))
        context.fill(CGRect(x: point.x, y: point.y - size * 1.5, width: pixel, height: size * 1.5))
        context.fill(CGRect(x: point.x + size, y: point.y - size, width: pixel, height: size))
    }
}
