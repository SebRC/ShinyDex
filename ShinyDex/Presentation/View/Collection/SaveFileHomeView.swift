import UIKit

final class SaveFileHomeView: UIView {
    fileprivate enum Motion {
        static let walkSpeed: CGFloat = 22
        static let stepDuration: CFTimeInterval = 0.18
        static let idleDuration: CFTimeInterval = 0.5
        static let shortestPause: CFTimeInterval = 0.8
        static let longestPause: CFTimeInterval = 3
        static let longestWalk: CGFloat = 70
        static let recallDuration: CFTimeInterval = 0.3
        static let releaseDuration: CFTimeInterval = 0.3
        static let sparkleDuration: CFTimeInterval = 0.6
        static let wobbleShakeDuration: CFTimeInterval = 0.4
        static let wobbleShakes: Double = 2
        static let wobbleAngle: CGFloat = 0.35
        static let shortestWobbleGap: CFTimeInterval = 2
        static let longestWobbleGap: CFTimeInterval = 6
    }

    struct Resident {
        let sheet: OverworldSheet
        let ball: UIImage?
    }

    fileprivate enum Presence: Equatable {
        case out
        case recalling(since: CFTimeInterval)
        case inBall
        case releasing(since: CFTimeInterval)
    }

    fileprivate final class Wanderer {
        let sheet: OverworldSheet
        let layer = CALayer()
        let ballLayer = CALayer()
        var position: CGPoint
        var target: CGPoint
        var pauseUntil: CFTimeInterval
        var facesLeft = false
        var presence = Presence.out
        var sparkle: PlaybackSparkleView?
        var sparkleStartedAt: CFTimeInterval = 0
        var nextWobbleAt: CFTimeInterval = 0

        init(resident: Resident, position: CGPoint, pauseUntil: CFTimeInterval) {
            sheet = resident.sheet
            self.position = position
            target = position
            self.pauseUntil = pauseUntil
            layer.contents = sheet.image
            layer.magnificationFilter = .nearest
            layer.contentsGravity = .resize
            layer.contentsRect = sheet.makeContentsRect(ofFrame: sheet.forwardFrame)
            ballLayer.contents = resident.ball?.cgImage
            ballLayer.magnificationFilter = .nearest
            ballLayer.contentsGravity = .resize
            ballLayer.anchorPoint = CGPoint(x: 0.5, y: 1)
            ballLayer.isHidden = true
        }
    }

    static let height: CGFloat = 200
    fileprivate static let groundPerSpriteArea: CGFloat = 3
    fileprivate static let zoomButtonDiameter: CGFloat = 36
    fileprivate static let zoomDuration: TimeInterval = 0.35
    fileprivate static let ballTouchSlop: CGFloat = Spacing.medium

    fileprivate let pixelScale: CGFloat
    fileprivate let scrollView = UIScrollView()
    fileprivate let world = UIView()
    fileprivate let groundLayer = CALayer()
    fileprivate let zoomButton = UIButton.makeRoundButton(.secondary, symbolName: "minus.magnifyingglass", diameter: SaveFileHomeView.zoomButtonDiameter)
    fileprivate var isZoomedOut = false
    fileprivate var zoomedInOffset = CGPoint.zero
    fileprivate var wanderers = [Wanderer]()
    fileprivate let residents: [Resident]
    fileprivate var displayLink: CADisplayLink?
    fileprivate var lastTimestamp: CFTimeInterval?
    fileprivate var clock: CFTimeInterval = 0
    fileprivate var generator = SystemRandomNumberGenerator()

    init(residents: [Resident], pixelScale: CGFloat = 2) {
        self.residents = residents
        self.pixelScale = pixelScale
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerRadius = CornerRadius.standard
        backgroundColor = Color.surface
        if let grass = UIImage(named: "scenery-route-ground") {
            groundLayer.backgroundColor = UIColor(patternImage: grass.scaled(by: pixelScale)).cgColor
        }
        world.layer.addSublayer(groundLayer)
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceVertical = false
        scrollView.isDirectionalLockEnabled = true
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.addSubview(world)
        scrollView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(worldTapped)))
        addSubview(scrollView)
        zoomButton.accessibilityLabel = "Zoom out"
        zoomButton.addTarget(self, action: #selector(zoomPressed), for: .touchUpInside)
        addAutoLayoutSubviews(zoomButton)
        NSLayoutConstraint.activate([
            zoomButton.widthAnchor.constraint(equalToConstant: Self.zoomButtonDiameter),
            zoomButton.heightAnchor.constraint(equalToConstant: Self.zoomButtonDiameter),
            zoomButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Spacing.small),
            zoomButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Spacing.small)
        ])
        scrollView.isAccessibilityElement = true
        scrollView.accessibilityLabel = residents.count == 1 ? "1 shiny walking around" : "\(residents.count) shinies walking around"
        accessibilityElements = [scrollView, zoomButton]
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scrollView.frame = bounds
        guard bounds.width > 0 else { return }
        let worldWidth = calculateWorldWidth()
        world.bounds = CGRect(x: 0, y: 0, width: worldWidth, height: bounds.height)
        groundLayer.frame = world.bounds.insetBy(dx: 0, dy: -bounds.height * worldWidth / bounds.width)
        zoomButton.isHidden = worldWidth <= bounds.width
        applyZoom()
        guard wanderers.isEmpty else { return }
        wanderers = residents.map { resident in
            let wanderer = Wanderer(resident: resident, position: makeRandomSpot(for: resident.sheet), pauseUntil: Double.random(in: 0...Motion.longestPause, using: &generator))
            world.layer.addSublayer(wanderer.layer)
            world.layer.addSublayer(wanderer.ballLayer)
            return wanderer
        }
        render()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            scrollView.flashScrollIndicators()
        }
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

    @objc fileprivate func zoomPressed() {
        if !isZoomedOut {
            zoomedInOffset = scrollView.contentOffset
        }
        isZoomedOut.toggle()
        zoomButton.configuration?.image = UIImage.makeSymbol(isZoomedOut ? "plus.magnifyingglass" : "minus.magnifyingglass", pointSize: 16, weight: .bold)
        zoomButton.accessibilityLabel = isZoomedOut ? "Zoom in" : "Zoom out"
        let duration = UIAccessibility.isReduceMotionEnabled ? 0 : Self.zoomDuration
        UIView.animate(withDuration: duration, delay: 0, options: .curveEaseInOut) {
            self.applyZoom()
            self.scrollView.contentOffset = self.isZoomedOut ? .zero : self.zoomedInOffset
        }
    }

    fileprivate func applyZoom() {
        let worldSize = world.bounds.size
        let scale = isZoomedOut ? min(1, bounds.width / worldSize.width) : 1
        let shownWidth = worldSize.width * scale
        world.transform = CGAffineTransform(scaleX: scale, y: scale)
        world.center = CGPoint(x: shownWidth / 2, y: bounds.height / 2)
        scrollView.contentSize = CGSize(width: shownWidth, height: bounds.height)
        scrollView.isScrollEnabled = !isZoomedOut
    }

    @objc fileprivate func worldTapped(_ gesture: UITapGestureRecognizer) {
        guard let wanderer = findWanderer(at: gesture.location(in: world)) else { return }
        switch wanderer.presence {
        case .out:
            recall(wanderer)
        case .inBall:
            release(wanderer)
        case .recalling, .releasing:
            break
        }
    }

    fileprivate func findWanderer(at point: CGPoint) -> Wanderer? {
        let touched = wanderers.filter { wanderer in
            switch wanderer.presence {
            case .out:
                return wanderer.layer.frame.contains(point)
            case .inBall:
                return wanderer.ballLayer.frame.insetBy(dx: -Self.ballTouchSlop, dy: -Self.ballTouchSlop).contains(point)
            case .recalling, .releasing:
                return false
            }
        }
        return touched.max { $0.position.y < $1.position.y }
    }

    fileprivate func recall(_ wanderer: Wanderer) {
        wanderer.target = wanderer.position
        guard !UIAccessibility.isReduceMotionEnabled else {
            settleInBall(wanderer)
            render()
            return
        }
        wanderer.presence = .recalling(since: clock)
    }

    fileprivate func release(_ wanderer: Wanderer) {
        guard !UIAccessibility.isReduceMotionEnabled else {
            wanderer.presence = .out
            Haptics.playBulk()
            render()
            return
        }
        wanderer.presence = .releasing(since: clock)
    }

    fileprivate func settleInBall(_ wanderer: Wanderer) {
        wanderer.presence = .inBall
        scheduleWobble(of: wanderer)
        Haptics.playBulk()
    }

    fileprivate func scheduleWobble(of wanderer: Wanderer) {
        wanderer.nextWobbleAt = clock + Double.random(in: Motion.shortestWobbleGap...Motion.longestWobbleGap, using: &generator)
    }

    fileprivate func calculateWobbleAngle(of wanderer: Wanderer) -> CGFloat {
        guard wanderer.presence == .inBall else { return 0 }
        let shake = (clock - wanderer.nextWobbleAt) / Motion.wobbleShakeDuration
        guard shake >= 0 && shake < Motion.wobbleShakes else { return 0 }
        return CGFloat(sin(2 * .pi * shake)) * Motion.wobbleAngle
    }

    @objc fileprivate func tick(_ link: CADisplayLink) {
        let delta = lastTimestamp.map { min(link.timestamp - $0, 0.1) } ?? 0
        lastTimestamp = link.timestamp
        clock += delta
        for wanderer in wanderers {
            advancePresence(of: wanderer)
            step(wanderer, by: delta)
        }
        render()
    }

    fileprivate func advancePresence(of wanderer: Wanderer) {
        switch wanderer.presence {
        case .recalling(let since) where clock - since >= Motion.recallDuration:
            settleInBall(wanderer)
        case .inBall where clock >= wanderer.nextWobbleAt + Motion.wobbleShakes * Motion.wobbleShakeDuration:
            scheduleWobble(of: wanderer)
        case .releasing(let since) where clock - since >= Motion.releaseDuration:
            wanderer.presence = .out
            wanderer.pauseUntil = clock + Motion.shortestPause
            startSparkle(over: wanderer)
            Haptics.playBulk()
        default:
            break
        }
    }

    fileprivate func startSparkle(over wanderer: Wanderer) {
        let sparkle = PlaybackSparkleView()
        sparkle.pixelScale = pixelScale
        sparkle.isHidden = false
        world.addSubview(sparkle)
        wanderer.sparkle = sparkle
        wanderer.sparkleStartedAt = clock
    }

    fileprivate func step(_ wanderer: Wanderer, by delta: CFTimeInterval) {
        guard wanderer.presence == .out, clock >= wanderer.pauseUntil else { return }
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
            let size = calculateSpriteSize(of: wanderer.sheet)
            let growth = calculateGrowth(of: wanderer)
            wanderer.layer.bounds = CGRect(origin: .zero, size: size)
            wanderer.layer.position = CGPoint(x: wanderer.position.x, y: wanderer.position.y - size.height * growth / 2)
            wanderer.layer.zPosition = wanderer.position.y
            wanderer.layer.isHidden = growth == 0
            renderBall(of: wanderer)
            renderSparkle(of: wanderer, spriteSize: size)
            let isWalking = wanderer.presence == .out && clock >= wanderer.pauseUntil && wanderer.position != wanderer.target
            let frame: Int
            if isWalking {
                frame = wanderer.sheet.stepFrames[Int(clock / Motion.stepDuration) % wanderer.sheet.stepFrames.count]
            }
            else {
                let idle = wanderer.sheet.idleFrames.isEmpty ? [wanderer.sheet.forwardFrame] : wanderer.sheet.idleFrames
                frame = idle[Int(clock / Motion.idleDuration) % idle.count]
            }
            wanderer.layer.contentsRect = wanderer.sheet.makeContentsRect(ofFrame: frame)
            wanderer.layer.transform = CATransform3DMakeScale(isWalking && wanderer.facesLeft ? -growth : growth, growth, 1)
        }
        CATransaction.commit()
    }

    fileprivate func calculateGrowth(of wanderer: Wanderer) -> CGFloat {
        switch wanderer.presence {
        case .out:
            return 1
        case .recalling(let since):
            return 1 - CGFloat(min((clock - since) / Motion.recallDuration, 1))
        case .inBall:
            return 0
        case .releasing(let since):
            return CGFloat(min((clock - since) / Motion.releaseDuration, 1))
        }
    }

    fileprivate func renderBall(of wanderer: Wanderer) {
        switch wanderer.presence {
        case .recalling, .inBall:
            let side = CGFloat(CatchPlaybackView.ballSideInPixels) * pixelScale
            wanderer.ballLayer.isHidden = false
            wanderer.ballLayer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            wanderer.ballLayer.position = wanderer.position
            wanderer.ballLayer.transform = CATransform3DMakeRotation(calculateWobbleAngle(of: wanderer), 0, 0, 1)
            wanderer.ballLayer.zPosition = wanderer.position.y + 1
        case .out, .releasing:
            wanderer.ballLayer.isHidden = true
        }
    }

    fileprivate func renderSparkle(of wanderer: Wanderer, spriteSize: CGSize) {
        guard let sparkle = wanderer.sparkle else { return }
        let progress = CGFloat((clock - wanderer.sparkleStartedAt) / Motion.sparkleDuration)
        guard progress < 1 else {
            sparkle.removeFromSuperview()
            wanderer.sparkle = nil
            return
        }
        let side = PlaybackSparkleView.sizeInPixels * pixelScale
        sparkle.frame = CGRect(x: wanderer.position.x - side / 2, y: wanderer.position.y - spriteSize.height / 2 - side / 2, width: side, height: side)
        sparkle.layer.zPosition = wanderer.position.y + 1
        sparkle.progress = progress
    }

    fileprivate func findWalkableArea(for sheet: OverworldSheet) -> CGRect {
        let size = calculateSpriteSize(of: sheet)
        return CGRect(x: size.width / 2, y: size.height, width: max(world.bounds.width - size.width, 1), height: max(world.bounds.height - size.height, 1))
    }

    fileprivate func calculateWorldWidth() -> CGFloat {
        let spriteArea = residents.map { calculateSpriteSize(of: $0.sheet) }.reduce(0) { $0 + $1.width * $1.height }
        let roomyWidth = spriteArea * Self.groundPerSpriteArea / bounds.height
        return max(bounds.width, roomyWidth.rounded(.up))
    }

    fileprivate func calculateSpriteSize(of sheet: OverworldSheet) -> CGSize {
        return CGSize(width: sheet.frameSizeInPixels.width * pixelScale, height: sheet.frameSizeInPixels.height * pixelScale)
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
