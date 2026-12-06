import UIKit

final class SaveFileHomeView: UIView {
    fileprivate enum Motion {
        static let walkSpeed: CGFloat = 22
        static let travelSpeed: CGFloat = 60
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
        static let liftHeight: CGFloat = 6
        static let cameraEase: CGFloat = 0.12
        static let cameraPanDuration: CFTimeInterval = 0.5
        static let weatherSlowdown: CGFloat = 0.7
        static let rainyWaterTypeSpeedup: CGFloat = 1.3
        static let rainyWaterTypeReach: CGFloat = 1.5
        static let nightPauseFactor: Double = 1.6
        static let nightHuddlePull: CGFloat = 0.55
        static let shortestRainSplashGap: CFTimeInterval = 0.05
        static let longestRainSplashGap: CFTimeInterval = 0.16
        static let greetingDuration: CFTimeInterval = 2
        static let greetingReachInPixels: CGFloat = 30
        static let greetingRowSlackInPixels: CGFloat = 14
        static let shortestGreetingGap: CFTimeInterval = 12
        static let longestGreetingGap: CFTimeInterval = 25
        static let emoteGapInPixels: CGFloat = 6
    }

    struct Resident {
        let id: CatchID
        let sheet: OverworldSheet
        let ball: UIImage?
        var traits: LivesHereResidentTraits?
    }

    fileprivate enum Presence: Equatable {
        case out
        case recalling(since: CFTimeInterval)
        case inBall
        case releasing(since: CFTimeInterval)
    }

    fileprivate enum Journey {
        case roaming
        case arriving
        case leaving(completion: () -> Void)
    }

    fileprivate final class Wanderer {
        let id: CatchID
        let sheet: OverworldSheet
        let layer = CALayer()
        let ballLayer = CALayer()
        var position: CGPoint
        var target: CGPoint
        var pauseUntil: CFTimeInterval
        var facesLeft = false
        var presence = Presence.out
        var journey = Journey.roaming
        var isLifted = false
        var sparkle: PlaybackSparkleView?
        var sparkleStartedAt: CFTimeInterval = 0
        var nextWobbleAt: CFTimeInterval = 0
        let traits: LivesHereResidentTraits?
        var greetingUntil: CFTimeInterval = 0
        var nextGreetingAt: CFTimeInterval

        init(resident: Resident, position: CGPoint, pauseUntil: CFTimeInterval) {
            id = resident.id
            sheet = resident.sheet
            traits = resident.traits
            nextGreetingAt = pauseUntil + Motion.shortestGreetingGap / 3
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

        func isGreeting(at clock: CFTimeInterval) -> Bool {
            return clock < greetingUntil
        }

        var isTravelling: Bool {
            if case .roaming = journey {
                return false
            }
            return true
        }
    }

    static let height: CGFloat = 200
    fileprivate static let groundPerSpriteArea: CGFloat = 3
    fileprivate static let zoomButtonDiameter: CGFloat = 36
    fileprivate static let zoomDuration: TimeInterval = 0.35
    fileprivate static let ballTouchSlop: CGFloat = Spacing.medium
    fileprivate static let dragThreshold: CGFloat = Spacing.small
    fileprivate static let edgeClearanceInPixels: CGFloat = 2
    fileprivate static let fireflyBandTop: CGFloat = 0.35
    fileprivate static let fireflyBandBottom: CGFloat = 0.75

    var onMove: ((CatchID) -> Void)?

    fileprivate let pixelScale: CGFloat
    fileprivate let scrollView = UIScrollView()
    fileprivate let world = UIView()
    fileprivate let groundLayer = CALayer()
    fileprivate let groundArt: LivesHereGroundArt
    fileprivate var edgeLayers = [CALayer]()
    fileprivate var edgesLaidOutFor = CGSize.zero
    fileprivate let weatherView = PlaybackWeatherView()
    fileprivate let timeTint = CALayer()
    fileprivate let weather: LivesHereWeather
    fileprivate let timeOfDay: LivesHereTimeOfDay
    fileprivate lazy var effects = LivesHereEffects(world: world.layer, pixelScale: pixelScale)
    fileprivate var nextRainSplashAt: CFTimeInterval = 0
    fileprivate let zoomButton = UIButton.makeRoundButton(.secondary, symbolName: "minus.magnifyingglass", diameter: SaveFileHomeView.zoomButtonDiameter)
    fileprivate let moveTarget = UIButton.make(.pill, title: "Move to Another Save File", symbolName: "arrow.left.arrow.right", typeStyle: .footnote, symbolSize: 13)
    fileprivate var isZoomedOut = false
    fileprivate var zoomedInOffset = CGPoint.zero
    fileprivate var wanderers = [Wanderer]()
    fileprivate let residents: [Resident]
    fileprivate let arrivingId: CatchID?
    fileprivate var liftOffset = CGPoint.zero
    fileprivate var liftStart = CGPoint.zero
    fileprivate var hasDraggedLifted = false
    fileprivate var displayLink: CADisplayLink?
    fileprivate var lastTimestamp: CFTimeInterval?
    fileprivate var clock: CFTimeInterval = 0
    fileprivate var generator = SystemRandomNumberGenerator()

    init(residents: [Resident], scene: LivesHereScene, arrivingId: CatchID? = nil, pixelScale: CGFloat = 2) {
        self.residents = residents
        groundArt = LivesHereGroundArt.make(for: scene.ground)
        timeOfDay = scene.timeOfDay.resolveNow()
        weather = scene.weather.resolve(on: scene.ground, at: timeOfDay)
        self.arrivingId = arrivingId
        self.pixelScale = pixelScale
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerRadius = CornerRadius.standard
        backgroundColor = Color.surface
        groundLayer.backgroundColor = groundArt.makeGroundColor(pixelScale: pixelScale)
        world.layer.addSublayer(groundLayer)
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceVertical = false
        scrollView.isDirectionalLockEnabled = true
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.addSubview(world)
        scrollView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(worldTapped)))
        scrollView.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(residentHeld)))
        addSubview(scrollView)
        timeTint.backgroundColor = timeOfDay.tint?.cgColor
        timeTint.isHidden = timeOfDay.tint == nil
        layer.addSublayer(timeTint)
        weatherView.weather = OverworldSprites.Weather(livesHereWeather: weather)
        weatherView.pixelScale = pixelScale
        weatherView.isHidden = weather == .clear
        addSubview(weatherView)
        zoomButton.accessibilityLabel = "Zoom out"
        zoomButton.addTarget(self, action: #selector(zoomPressed), for: .touchUpInside)
        moveTarget.isUserInteractionEnabled = false
        moveTarget.alpha = 0
        addAutoLayoutSubviews(zoomButton, moveTarget)
        NSLayoutConstraint.activate([
            zoomButton.widthAnchor.constraint(equalToConstant: Self.zoomButtonDiameter),
            zoomButton.heightAnchor.constraint(equalToConstant: Self.zoomButtonDiameter),
            zoomButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Spacing.small),
            zoomButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Spacing.small),
            moveTarget.centerXAnchor.constraint(equalTo: centerXAnchor),
            moveTarget.topAnchor.constraint(equalTo: topAnchor, constant: Spacing.small)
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
        weatherView.frame = bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        timeTint.frame = bounds
        CATransaction.commit()
        weatherView.groundTop = bounds.height * Self.fireflyBandTop
        weatherView.groundBottom = bounds.height * Self.fireflyBandBottom
        guard bounds.width > 0 else { return }
        let worldWidth = calculateWorldWidth()
        world.bounds = CGRect(x: 0, y: 0, width: worldWidth, height: bounds.height)
        groundLayer.frame = world.bounds.insetBy(dx: 0, dy: -bounds.height * worldWidth / bounds.width)
        layOutEdges()
        zoomButton.isHidden = worldWidth <= bounds.width
        applyZoom()
        guard wanderers.isEmpty else { return }
        wanderers = residents.map { resident in
            let wanderer = Wanderer(resident: resident, position: makeRandomSpot(for: resident.sheet), pauseUntil: Double.random(in: 0...Motion.longestPause, using: &generator))
            world.layer.addSublayer(wanderer.layer)
            world.layer.addSublayer(wanderer.ballLayer)
            return wanderer
        }
        if let arriving = wanderers.first(where: { $0.id == arrivingId }) {
            startArrival(of: arriving)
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

    // MARK: Travel

    func walkOut(_ id: CatchID, completion: @escaping () -> Void) {
        guard let wanderer = wanderers.first(where: { $0.id == id }), !UIAccessibility.isReduceMotionEnabled, window != nil else {
            completion()
            return
        }
        if isZoomedOut {
            zoomPressed()
        }
        wanderer.presence = .out
        wanderer.isLifted = false
        wanderer.pauseUntil = clock + Motion.cameraPanDuration
        let maximumOffset = max(world.bounds.width - bounds.width, 0)
        let centeredOffset = CGPoint(x: min(max(wanderer.position.x - bounds.width / 2, 0), maximumOffset), y: 0)
        scrollView.setContentOffset(centeredOffset, animated: true)
        let visible = CGRect(origin: centeredOffset, size: bounds.size)
        let halfWidth = calculateSpriteSize(of: wanderer.sheet).width / 2
        let exitsLeft = wanderer.position.x - visible.minX < visible.maxX - wanderer.position.x
        wanderer.target = CGPoint(x: exitsLeft ? visible.minX - halfWidth * 2 : visible.maxX + halfWidth * 2, y: wanderer.position.y)
        wanderer.journey = .leaving(completion: completion)
    }

    fileprivate func startArrival(of wanderer: Wanderer) {
        let maximumOffset = max(world.bounds.width - bounds.width, 0)
        scrollView.contentOffset = CGPoint(x: min(max(wanderer.position.x - bounds.width / 2, 0), maximumOffset), y: 0)
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let halfWidth = calculateSpriteSize(of: wanderer.sheet).width / 2
        wanderer.target = wanderer.position
        wanderer.position = CGPoint(x: scrollView.contentOffset.x - halfWidth * 2, y: wanderer.target.y)
        wanderer.pauseUntil = 0
        wanderer.journey = .arriving
    }

    fileprivate func finishTravel(of wanderer: Wanderer) {
        switch wanderer.journey {
        case .roaming:
            break
        case .arriving:
            wanderer.journey = .roaming
            startSparkle(over: wanderer)
            Haptics.playBulk()
        case .leaving(let completion):
            wanderer.layer.removeFromSuperlayer()
            wanderer.ballLayer.removeFromSuperlayer()
            wanderer.sparkle?.removeFromSuperview()
            wanderers.removeAll { $0 === wanderer }
            completion()
        }
    }

    // MARK: Zoom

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

    // MARK: Gestures

    @objc fileprivate func worldTapped(_ gesture: UITapGestureRecognizer) {
        guard let wanderer = findWanderer(at: gesture.location(in: world)), !wanderer.isTravelling else { return }
        switch wanderer.presence {
        case .out:
            recall(wanderer)
        case .inBall:
            release(wanderer)
        case .recalling, .releasing:
            break
        }
    }

    @objc fileprivate func residentHeld(_ gesture: UILongPressGestureRecognizer) {
        let point = gesture.location(in: world)
        switch gesture.state {
        case .began:
            guard let wanderer = findWanderer(at: point), !wanderer.isTravelling else { return }
            wanderer.isLifted = true
            wanderer.greetingUntil = 0
            wanderer.facesLeft = false
            liftOffset = CGPoint(x: wanderer.position.x - point.x, y: wanderer.position.y - point.y)
            liftStart = point
            hasDraggedLifted = false
            Haptics.tap()
            if onMove != nil {
                showMoveTarget(true)
            }
            render()
        case .changed:
            guard let wanderer = findLiftedWanderer(), onMove != nil else { return }
            hasDraggedLifted = hasDraggedLifted || hypot(point.x - liftStart.x, point.y - liftStart.y) > Self.dragThreshold
            wanderer.position = CGPoint(x: point.x + liftOffset.x, y: point.y + liftOffset.y)
            wanderer.target = wanderer.position
            highlightMoveTarget(isTargeted(gesture))
            render()
        case .ended, .cancelled, .failed:
            guard let wanderer = findLiftedWanderer() else { return }
            wanderer.isLifted = false
            showMoveTarget(false)
            wanderer.target = clampToWalkableArea(wanderer.position, for: wanderer.sheet)
            wanderer.pauseUntil = clock
            render()
            if gesture.state == .ended && hasDraggedLifted && isTargeted(gesture) {
                onMove?(wanderer.id)
            }
        default:
            break
        }
    }

    fileprivate func isTargeted(_ gesture: UIGestureRecognizer) -> Bool {
        return moveTarget.frame.insetBy(dx: -Spacing.medium, dy: -Spacing.medium).contains(gesture.location(in: self))
    }

    fileprivate func showMoveTarget(_ isShown: Bool) {
        highlightMoveTarget(false)
        UIView.animate(withDuration: 0.2) {
            self.moveTarget.alpha = isShown ? 1 : 0
        }
    }

    fileprivate func highlightMoveTarget(_ isHighlighted: Bool) {
        let scale: CGFloat = isHighlighted ? 1.12 : 1
        guard moveTarget.transform.a != scale else { return }
        if isHighlighted {
            Haptics.tap()
        }
        UIView.animate(withDuration: 0.15) {
            self.moveTarget.transform = CGAffineTransform(scaleX: scale, y: scale)
        }
    }

    fileprivate func findLiftedWanderer() -> Wanderer? {
        return wanderers.first { $0.isLifted }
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

    // MARK: Ball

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

    // MARK: Animation

    @objc fileprivate func tick(_ link: CADisplayLink) {
        let delta = lastTimestamp.map { min(link.timestamp - $0, 0.1) } ?? 0
        lastTimestamp = link.timestamp
        clock += delta
        for wanderer in wanderers {
            advancePresence(of: wanderer)
            step(wanderer, by: delta)
        }
        startGreetings()
        splashRain()
        effects.advance(to: clock)
        followTravellers()
        render()
        animateWeather()
    }

    fileprivate func animateWeather() {
        guard !weatherView.isHidden else { return }
        weatherView.elapsed = clock
        weatherView.setNeedsDisplay()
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

    fileprivate func followTravellers() {
        guard !isZoomedOut, !scrollView.isTracking, !scrollView.isDecelerating,
              let traveller = wanderers.first(where: { if case .arriving = $0.journey { return true } else { return false } }) else { return }
        let maximumOffset = max(world.bounds.width - bounds.width, 0)
        let desired = min(max(traveller.position.x - bounds.width / 2, 0), maximumOffset)
        let current = scrollView.contentOffset.x
        scrollView.contentOffset.x = current + (desired - current) * Motion.cameraEase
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
        guard wanderer.presence == .out, !wanderer.isLifted, clock >= wanderer.pauseUntil else { return }
        let offset = CGPoint(x: wanderer.target.x - wanderer.position.x, y: wanderer.target.y - wanderer.position.y)
        let distance = hypot(offset.x, offset.y)
        guard distance > 0.5 else {
            wanderer.position = wanderer.target
            if wanderer.isTravelling {
                finishTravel(of: wanderer)
                return
            }
            let pauseFactor = timeOfDay == .night ? Motion.nightPauseFactor : 1
            wanderer.pauseUntil = clock + Double.random(in: Motion.shortestPause...Motion.longestPause, using: &generator) * pauseFactor
            chooseNextSpot(for: wanderer)
            return
        }
        let speed = wanderer.isTravelling ? Motion.travelSpeed : Motion.walkSpeed * calculateWeatherPace(of: wanderer)
        let travel = min(speed * pixelScale * CGFloat(delta), distance)
        wanderer.position = CGPoint(x: wanderer.position.x + offset.x / distance * travel, y: wanderer.position.y + offset.y / distance * travel)
        if abs(offset.x) > 0.5 {
            wanderer.facesLeft = offset.x < 0
        }
    }

    fileprivate func calculateWeatherPace(of wanderer: Wanderer) -> CGFloat {
        if weather == .rain && wanderer.traits?.isWaterType == true {
            return Motion.rainyWaterTypeSpeedup
        }
        return weather.slowsWalking ? Motion.weatherSlowdown : 1
    }

    fileprivate func render() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for wanderer in wanderers {
            let size = calculateSpriteSize(of: wanderer.sheet)
            let growth = calculateGrowth(of: wanderer)
            let lift = wanderer.isLifted ? Motion.liftHeight * pixelScale : 0
            wanderer.layer.bounds = CGRect(origin: .zero, size: size)
            wanderer.layer.position = CGPoint(x: wanderer.position.x, y: wanderer.position.y - lift - size.height * growth / 2)
            wanderer.layer.zPosition = wanderer.isLifted ? world.bounds.height * 2 : wanderer.position.y
            wanderer.layer.isHidden = growth == 0
            renderBall(of: wanderer)
            renderSparkle(of: wanderer, spriteSize: size)
            let isWalking = wanderer.presence == .out && !wanderer.isLifted && clock >= wanderer.pauseUntil && wanderer.position != wanderer.target
            let isGreeting = wanderer.presence == .out && wanderer.isGreeting(at: clock)
            let frame: Int
            if isWalking {
                frame = wanderer.sheet.stepFrames[Int(clock / Motion.stepDuration) % wanderer.sheet.stepFrames.count]
            }
            else if isGreeting, let sideFrame = wanderer.sheet.stepFrames.first {
                frame = sideFrame
            }
            else {
                let idle = wanderer.sheet.idleFrames.isEmpty ? [wanderer.sheet.forwardFrame] : wanderer.sheet.idleFrames
                frame = idle[Int(clock / Motion.idleDuration) % idle.count]
            }
            wanderer.layer.contentsRect = wanderer.sheet.makeContentsRect(ofFrame: frame)
            wanderer.layer.transform = CATransform3DMakeScale((isWalking || isGreeting) && wanderer.facesLeft ? -growth : growth, growth, 1)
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
            wanderer.ballLayer.zPosition = wanderer.isLifted ? world.bounds.height * 2 : wanderer.position.y + 1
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

    // MARK: Ground

    fileprivate func layOutEdges() {
        guard world.bounds.size != edgesLaidOutFor else { return }
        edgesLaidOutFor = world.bounds.size
        edgeLayers.forEach { $0.removeFromSuperlayer() }
        edgeLayers = groundArt.makeEdgeLayers(width: world.bounds.width, height: world.bounds.height, pixelScale: pixelScale)
        edgeLayers.forEach(world.layer.addSublayer)
    }

    fileprivate func findWalkableArea(for sheet: OverworldSheet) -> CGRect {
        let size = calculateSpriteSize(of: sheet)
        let top = max(size.height, (groundArt.topBandInPixels + Self.edgeClearanceInPixels) * pixelScale)
        let bottom = world.bounds.height - (groundArt.bottomBandInPixels + Self.edgeClearanceInPixels) * pixelScale
        return CGRect(x: size.width / 2, y: top, width: max(world.bounds.width - size.width, 1), height: max(bottom - top, 1))
    }

    fileprivate func calculateWorldWidth() -> CGFloat {
        let spriteArea = residents.map { calculateSpriteSize(of: $0.sheet) }.reduce(0) { $0 + $1.width * $1.height }
        let roomyWidth = spriteArea * Self.groundPerSpriteArea / bounds.height
        return max(bounds.width, roomyWidth.rounded(.up))
    }

    fileprivate func calculateSpriteSize(of sheet: OverworldSheet) -> CGSize {
        return CGSize(width: sheet.frameSizeInPixels.width * pixelScale, height: sheet.frameSizeInPixels.height * pixelScale)
    }

    fileprivate func clampToWalkableArea(_ point: CGPoint, for sheet: OverworldSheet) -> CGPoint {
        let area = findWalkableArea(for: sheet)
        return CGPoint(x: min(max(point.x, area.minX), area.maxX), y: min(max(point.y, area.minY), area.maxY))
    }

    fileprivate func makeRandomSpot(for sheet: OverworldSheet) -> CGPoint {
        let area = findWalkableArea(for: sheet)
        return CGPoint(x: CGFloat.random(in: area.minX...area.maxX, using: &generator), y: CGFloat.random(in: area.minY...area.maxY, using: &generator))
    }

    fileprivate func makeNextSpot(from position: CGPoint, for sheet: OverworldSheet, reachFactor: CGFloat = 1) -> CGPoint {
        let reach = Motion.longestWalk * pixelScale * reachFactor
        let x = position.x + CGFloat.random(in: -reach...reach, using: &generator)
        let y = position.y + CGFloat.random(in: -reach / 2...reach / 2, using: &generator)
        return clampToWalkableArea(CGPoint(x: x, y: y), for: sheet)
    }

    // MARK: Life

    fileprivate func chooseNextSpot(for wanderer: Wanderer) {
        let reachFactor = weather == .rain && wanderer.traits?.isWaterType == true ? Motion.rainyWaterTypeReach : 1
        var spot = makeNextSpot(from: wanderer.position, for: wanderer.sheet, reachFactor: reachFactor)
        if timeOfDay == .night {
            let huddle = CGPoint(x: scrollView.contentOffset.x + bounds.width / 2, y: findWalkableArea(for: wanderer.sheet).midY)
            spot = CGPoint(x: spot.x + (huddle.x - spot.x) * Motion.nightHuddlePull, y: spot.y + (huddle.y - spot.y) * Motion.nightHuddlePull)
        }
        wanderer.target = clampToWalkableArea(spot, for: wanderer.sheet)
    }

    fileprivate func splashRain() {
        guard weather == .rain, clock >= nextRainSplashAt, let sheet = residents.first?.sheet else { return }
        nextRainSplashAt = clock + Double.random(in: Motion.shortestRainSplashGap...Motion.longestRainSplashGap, using: &generator)
        let area = findWalkableArea(for: sheet)
        let left = max(scrollView.contentOffset.x, 0)
        let x = CGFloat.random(in: left...max(left + bounds.width, left + 1), using: &generator)
        effects.addSplash(at: CGPoint(x: x, y: CGFloat.random(in: area.minY...area.maxY, using: &generator)), now: clock)
    }

    fileprivate func startGreetings() {
        let ready = wanderers.filter { $0.presence == .out && !$0.isLifted && !$0.isTravelling && !$0.isGreeting(at: clock) && clock >= $0.nextGreetingAt }
        guard ready.count >= 2 else { return }
        let reach = Motion.greetingReachInPixels * pixelScale
        let rowSlack = Motion.greetingRowSlackInPixels * pixelScale
        for (index, first) in ready.enumerated() {
            for second in ready[(index + 1)...] where abs(first.position.x - second.position.x) < reach && abs(first.position.y - second.position.y) < rowSlack {
                greet(first, second)
                return
            }
        }
    }

    fileprivate func greet(_ first: Wanderer, _ second: Wanderer) {
        let until = clock + Motion.greetingDuration
        for (wanderer, other) in [(first, second), (second, first)] {
            wanderer.target = wanderer.position
            wanderer.pauseUntil = until
            wanderer.greetingUntil = until
            wanderer.facesLeft = other.position.x < wanderer.position.x
            wanderer.nextGreetingAt = until + Double.random(in: Motion.shortestGreetingGap...Motion.longestGreetingGap, using: &generator)
        }
        let isFamily = first.traits != nil && first.traits?.evolutionLineRoot == second.traits?.evolutionLineRoot
        effects.addEmote(isFamily ? .heart : .note, at: findEmoteSpot(above: [first, second]), now: clock)
    }

    fileprivate func findEmoteSpot(above group: [Wanderer]) -> CGPoint {
        let x = group.map { $0.position.x }.reduce(0, +) / CGFloat(max(group.count, 1))
        let top = group.map { $0.position.y - calculateSpriteSize(of: $0.sheet).height }.min() ?? 0
        return CGPoint(x: x, y: max(top - Motion.emoteGapInPixels * pixelScale, Motion.emoteGapInPixels * pixelScale))
    }

}
