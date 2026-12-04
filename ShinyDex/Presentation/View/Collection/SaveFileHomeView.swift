import UIKit

final class SaveFileHomeView: UIView {
    fileprivate enum Motion {
        static let walkSpeed: CGFloat = 22
        static let stepDuration: CFTimeInterval = 0.18
        static let idleDuration: CFTimeInterval = 0.5
        static let shortestPause: CFTimeInterval = 0.8
        static let longestPause: CFTimeInterval = 3
        static let longestWalk: CGFloat = 70
    }

    fileprivate final class Wanderer {
        let sheet: OverworldSheet
        let layer = CALayer()
        var position: CGPoint
        var target: CGPoint
        var pauseUntil: CFTimeInterval
        var facesLeft = false

        init(sheet: OverworldSheet, position: CGPoint, pauseUntil: CFTimeInterval) {
            self.sheet = sheet
            self.position = position
            target = position
            self.pauseUntil = pauseUntil
            layer.contents = sheet.image
            layer.magnificationFilter = .nearest
            layer.contentsGravity = .resize
            layer.contentsRect = sheet.makeContentsRect(ofFrame: sheet.forwardFrame)
        }
    }

    static let height: CGFloat = 200

    fileprivate let pixelScale: CGFloat
    fileprivate let groundLayer = CALayer()
    fileprivate var wanderers = [Wanderer]()
    fileprivate var sheets: [OverworldSheet]
    fileprivate var displayLink: CADisplayLink?
    fileprivate var lastTimestamp: CFTimeInterval?
    fileprivate var clock: CFTimeInterval = 0
    fileprivate var generator = SystemRandomNumberGenerator()

    init(sheets: [OverworldSheet], pixelScale: CGFloat = 2) {
        self.sheets = sheets
        self.pixelScale = pixelScale
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerRadius = CornerRadius.standard
        backgroundColor = Color.surface
        if let grass = UIImage(named: "scenery-route-ground") {
            groundLayer.backgroundColor = UIColor(patternImage: grass.scaled(by: pixelScale)).cgColor
        }
        layer.addSublayer(groundLayer)
        isAccessibilityElement = true
        accessibilityLabel = sheets.count == 1 ? "1 shiny walking around" : "\(sheets.count) shinies walking around"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        groundLayer.frame = bounds
        guard wanderers.isEmpty, bounds.width > 0 else { return }
        wanderers = sheets.map { sheet in
            let wanderer = Wanderer(sheet: sheet, position: makeRandomSpot(for: sheet), pauseUntil: Double.random(in: 0...Motion.longestPause, using: &generator))
            layer.addSublayer(wanderer.layer)
            return wanderer
        }
        render()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil || UIAccessibility.isReduceMotionEnabled {
            displayLink?.invalidate()
            displayLink = nil
            return
        }
        guard displayLink == nil else { return }
        lastTimestamp = nil
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc fileprivate func tick(_ link: CADisplayLink) {
        let delta = lastTimestamp.map { min(link.timestamp - $0, 0.1) } ?? 0
        lastTimestamp = link.timestamp
        clock += delta
        for wanderer in wanderers {
            step(wanderer, by: delta)
        }
        render()
    }

    fileprivate func step(_ wanderer: Wanderer, by delta: CFTimeInterval) {
        guard clock >= wanderer.pauseUntil else { return }
        let offset = CGPoint(x: wanderer.target.x - wanderer.position.x, y: wanderer.target.y - wanderer.position.y)
        let distance = hypot(offset.x, offset.y)
        guard distance > 0.5 else {
            wanderer.position = wanderer.target
            wanderer.pauseUntil = clock + Double.random(in: Motion.shortestPause...Motion.longestPause, using: &generator)
            wanderer.target = makeNextSpot(from: wanderer.position, for: wanderer.sheet)
            return
        }
        let travel = min(Motion.walkSpeed * pixelScale * CGFloat(delta), distance)
        wanderer.position = CGPoint(x: wanderer.position.x + offset.x / distance * travel, y: wanderer.position.y + offset.y / distance * travel)
        if abs(offset.x) > 0.5 {
            wanderer.facesLeft = offset.x < 0
        }
    }

    fileprivate func render() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for wanderer in wanderers {
            let size = CGSize(width: wanderer.sheet.frameSizeInPixels.width * pixelScale, height: wanderer.sheet.frameSizeInPixels.height * pixelScale)
            wanderer.layer.bounds = CGRect(origin: .zero, size: size)
            wanderer.layer.position = CGPoint(x: wanderer.position.x, y: wanderer.position.y - size.height / 2)
            wanderer.layer.zPosition = wanderer.position.y
            let isWalking = clock >= wanderer.pauseUntil && wanderer.position != wanderer.target
            let frame: Int
            if isWalking {
                frame = wanderer.sheet.stepFrames[Int(clock / Motion.stepDuration) % wanderer.sheet.stepFrames.count]
            }
            else {
                let idle = wanderer.sheet.idleFrames.isEmpty ? [wanderer.sheet.forwardFrame] : wanderer.sheet.idleFrames
                frame = idle[Int(clock / Motion.idleDuration) % idle.count]
            }
            wanderer.layer.contentsRect = wanderer.sheet.makeContentsRect(ofFrame: frame)
            wanderer.layer.transform = isWalking && wanderer.facesLeft ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity
        }
        CATransaction.commit()
    }

    fileprivate func findWalkableArea(for sheet: OverworldSheet) -> CGRect {
        let size = CGSize(width: sheet.frameSizeInPixels.width * pixelScale, height: sheet.frameSizeInPixels.height * pixelScale)
        return CGRect(x: size.width / 2, y: size.height, width: max(bounds.width - size.width, 1), height: max(bounds.height - size.height, 1))
    }

    fileprivate func makeRandomSpot(for sheet: OverworldSheet) -> CGPoint {
        let area = findWalkableArea(for: sheet)
        return CGPoint(x: CGFloat.random(in: area.minX...area.maxX, using: &generator), y: CGFloat.random(in: area.minY...area.maxY, using: &generator))
    }

    fileprivate func makeNextSpot(from position: CGPoint, for sheet: OverworldSheet) -> CGPoint {
        let area = findWalkableArea(for: sheet)
        let reach = Motion.longestWalk * pixelScale
        let x = position.x + CGFloat.random(in: -reach...reach, using: &generator)
        let y = position.y + CGFloat.random(in: -reach / 2...reach / 2, using: &generator)
        return CGPoint(x: min(max(x, area.minX), area.maxX), y: min(max(y, area.minY), area.maxY))
    }
}

fileprivate extension UIImage {
    func scaled(by factor: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        let target = CGSize(width: size.width * factor, height: size.height * factor)
        return UIGraphicsImageRenderer(size: target, format: format).image { context in
            context.cgContext.interpolationQuality = .none
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
