import UIKit

final class JourneyPlaybackView: UIView, RecordablePlayback {
    struct Companion {
        let sheet: OverworldSheet
        let caption: String
        var encounters = 0
        var day: Int? = nil
        var ball: UIImage? = nil
        var isLuckiest = false
    }

    fileprivate enum Timing {
        static let intro: CFTimeInterval = 0.8
        static let longestJoinInterval: CFTimeInterval = 0.9
        static let shortestJoinInterval: CFTimeInterval = 0.35
        static let joiningBudget: CFTimeInterval = 12
        static let ballFlight: CFTimeInterval = 0.7
        static let ballPop: CFTimeInterval = 0.3
        static let joinTravel: CFTimeInterval = ballFlight + ballPop
        static let runAfterLastJoin: CFTimeInterval = 1.2
        static let stopping: CFTimeInterval = 0.5
        static let turnStagger: CFTimeInterval = 0.06
        static let hop: CFTimeInterval = 0.35
        static let ballRaiseStep: CFTimeInterval = 0.18
        static let endCardDelay: CFTimeInterval = 0.3
        static let fade: CFTimeInterval = 0.4
        static let playerStepsPerSecond: Double = 10
        static let companionStepsPerSecond: Double = 6
        static let companionStepStagger: CFTimeInterval = 0.13
        static let companionIdleStepsPerSecond: Double = 2.5
        static let sparkle: CFTimeInterval = 0.6
        static let counterPop: CFTimeInterval = 0.4
        static let crownDrop: CFTimeInterval = 0.45
        static let recordedEndHold: CFTimeInterval = 2.5
        static let tourSceneryDuration: CFTimeInterval = 3
    }

    fileprivate enum Metrics {
        static let pixelScales: [CGFloat] = [3, 2.5, 2, 1.5, 1]
        static let smallestPreferredPixelScale: CGFloat = 2
        static let maximumLanes = 3
        static let companionSpacing: CGFloat = 20
        static let largeCompanionSpacing: CGFloat = 36
        static let companionHalfWidth: CGFloat = 12
        static let largeCompanionHalfWidth: CGFloat = 24
        static let playerHalfWidth: CGFloat = 12
        static let laneGap: CGFloat = 12
        static let runSpeed: CGFloat = 64
        static let hopHeight: CGFloat = 6
        static let pathAboveBackLane: CGFloat = 10
        static let pathBelowFrontLane: CGFloat = 6
        static let counterPopScale: CGFloat = 0.3
        static let ballSizeInPixels = CGFloat(CatchPlaybackView.ballSideInPixels)
        static let ballArcHeight: CGFloat = 36
        static let ballSpins: CGFloat = 1.5
        static let poppedStartScale: CGFloat = 0.2
        static let crownOverlap: CGFloat = 1
        static let headMinimumCoverage = 6
        static let crownDropHeight: CGFloat = 14
        static let sceneryTileWidth: CGFloat = 32
    }

    fileprivate struct Formation {
        var pixelScale: CGFloat = 1
        var laneCount = 1
        var playerFeet = CGPoint.zero
        var companionFeet = [CGPoint]()
    }

    var onFinished: (() -> Void)?

    fileprivate let player: OverworldSpriteView
    fileprivate let companions: [Companion]
    fileprivate let companionViews: [OverworldSpriteView]
    fileprivate let sparkleViews: [PlaybackSparkleView]
    fileprivate let ballViews: [UIImageView]
    fileprivate let crownView = PlaybackCrownView()
    fileprivate let luckiestIndex: Int?
    fileprivate let luckiestHeadTop: CGPoint
    fileprivate let ground = PlaybackGroundView()
    fileprivate let titleLabel = UILabel(style: .title2, weight: .bold, color: Color.textPrimary)
    fileprivate let subtitleLabel = UILabel(style: .subheadline, weight: .semibold, color: Color.accent)
    fileprivate let captionLabel = UILabel(style: .footnote, weight: .semibold, color: Color.textSecondary)
    fileprivate let footerLabel = UILabel(style: .caption2, weight: .semibold, color: Color.textQuaternary)
    fileprivate static let recapLineCount = 4

    fileprivate let recapLabel = UILabel(style: .footnote, weight: .semibold, color: Color.textSecondary, lines: JourneyPlaybackView.recapLineCount)
    fileprivate let counterCaptionLabel = UILabel(style: .caption1, weight: .semibold, color: Color.textTertiary)
    fileprivate let counterLabel = UILabel(style: .title1, weight: .bold, color: Color.textPrimary)
    fileprivate let dayCaptionLabel = UILabel(style: .caption1, weight: .semibold, color: Color.textTertiary)
    fileprivate let dayLabel = UILabel(style: .title1, weight: .bold, color: Color.textPrimary)
    fileprivate let dateLabel = UILabel(style: .subheadline, weight: .semibold, color: Color.textSecondary)
    fileprivate let showsDays: Bool
    fileprivate let weatherView = PlaybackWeatherView()
    fileprivate var weatherOverride: OverworldSprites.Weather?
    fileprivate let startDate: Date?
    fileprivate let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMMMyyyy")
        return formatter
    }()
    fileprivate var formation = Formation()
    fileprivate var displayLink: CADisplayLink?
    fileprivate var startTime: CFTimeInterval?
    fileprivate var elapsed: CFTimeInterval = 0
    fileprivate var hasFinished = false
    fileprivate var isRecording = false

    var recordingDuration: CFTimeInterval {
        return duration + Timing.recordedEndHold
    }

    fileprivate var tourDuration: CFTimeInterval {
        guard ground.sceneries.count > 1 else { return 0 }
        let screenCrossing = Double(bounds.width / (Metrics.runSpeed * formation.pixelScale))
        return max(Timing.tourSceneryDuration, screenCrossing) * Double(ground.sceneries.count)
    }

    fileprivate var joinInterval: CFTimeInterval {
        let interval = min(max(Timing.joiningBudget / Double(max(companions.count, 1)), Timing.shortestJoinInterval), Timing.longestJoinInterval)
        return max(interval, tourDuration / Double(max(companions.count, 1)))
    }

    fileprivate var stopStart: CFTimeInterval {
        return max(findJoinStart(of: companions.count - 1) + Timing.joinTravel + Timing.runAfterLastJoin, Timing.intro + tourDuration)
    }

    fileprivate var stopEnd: CFTimeInterval {
        return stopStart + Timing.stopping
    }

    fileprivate var endCardStart: CFTimeInterval {
        return findTurnTime(ofSpriteAt: companions.count) + Timing.hop + Timing.endCardDelay
    }

    fileprivate var duration: CFTimeInterval {
        return endCardStart + Timing.fade
    }

    init(title: String, subtitle: String, player: OverworldSheet, companions: [Companion], recap: String? = nil, startDate: Date? = nil, sceneries: [OverworldSprites.SceneryArt] = [OverworldSprites.SceneryArt()],
         weather: OverworldSprites.Weather? = nil) {
        self.player = OverworldSpriteView(sheet: player)
        self.companions = companions
        companionViews = companions.map { OverworldSpriteView(sheet: $0.sheet) }
        sparkleViews = companions.map { _ in PlaybackSparkleView() }
        ballViews = companions.map { companion in
            let ball = UIImageView(image: companion.ball)
            ball.contentMode = .scaleAspectFit
            ball.layer.magnificationFilter = .nearest
            ball.isHidden = true
            return ball
        }
        showsDays = companions.contains { $0.day != nil }
        self.startDate = startDate
        ground.sceneries = sceneries
        weatherOverride = weather
        luckiestIndex = companions.firstIndex { $0.isLuckiest }
        luckiestHeadTop = luckiestIndex.map { index in
            let sheet = companions[index].sheet
            return sheet.findHeadTop(ofFrame: sheet.forwardFrame, width: Int(PlaybackCrownView.sizeInPixels.width), minimumCoverage: Metrics.headMinimumCoverage)
        } ?? .zero
        super.init(frame: .zero)
        backgroundColor = Color.background
        clipsToBounds = true
        titleLabel.text = title
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        subtitleLabel.text = subtitle
        subtitleLabel.textAlignment = .center
        captionLabel.textAlignment = .center
        footerLabel.text = "ShinyDex"
        recapLabel.text = recap
        recapLabel.textAlignment = .center
        counterCaptionLabel.text = "ENCOUNTERS"
        counterCaptionLabel.textAlignment = .center
        counterLabel.font = UIFont.make(.title1, weight: .bold, monospacedDigits: true)
        counterLabel.textAlignment = .center
        dayCaptionLabel.text = "DAYS"
        dayCaptionLabel.textAlignment = .center
        dayLabel.font = UIFont.make(.title1, weight: .bold, monospacedDigits: true)
        dayLabel.textAlignment = .center
        dayCaptionLabel.isHidden = !showsDays
        dayLabel.isHidden = !showsDays
        dateLabel.font = UIFont.make(.subheadline, weight: .semibold, monospacedDigits: true)
        dateLabel.textAlignment = .center
        dateLabel.isHidden = !showsDays || startDate == nil
        addSubview(ground)
        companionViews.forEach(addSubview)
        addSubview(self.player)
        sparkleViews.forEach(addSubview)
        ballViews.forEach(addSubview)
        weatherView.layer.zPosition = 10_000
        addSubview(weatherView)
        addSubview(crownView)
        addAutoLayoutSubviews(titleLabel, subtitleLabel, footerLabel)
        [captionLabel, recapLabel, counterCaptionLabel, counterLabel, dayCaptionLabel, dayLabel, dateLabel].forEach(addSubview)
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: Spacing.extraLarge),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Spacing.screenMargin),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Spacing.screenMargin),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: Spacing.extraSmall),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            footerLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            footerLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Spacing.medium)
        ])
        isAccessibilityElement = true
        accessibilityLabel = "Journey playback"
        let totalDays = companions.compactMap { $0.day }.max()
        accessibilityValue = ([title, subtitle, "\(companions.reduce(0) { $0 + $1.encounters }.grouped) encounters", totalDays.map { $0 == 1 ? "1 day" : "\($0.grouped) days" }].compactMap { $0 }
            + companions.map { $0.caption } + [recap].compactMap { $0 }).joined(separator: ", ")
        update()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        formation = JourneyPlaybackView.makeFormation(in: bounds, companions: companions)
        let scale = formation.pixelScale
        let backLaneY = formation.playerFeet.y - CGFloat(formation.laneCount - 1) * Metrics.laneGap * scale
        ground.frame = bounds
        weatherView.frame = bounds
        weatherView.pixelScale = scale
        ground.pixelScale = scale
        ground.pathTop = backLaneY - Metrics.pathAboveBackLane * scale
        ground.pathBottom = formation.playerFeet.y + Metrics.pathBelowFrontLane * scale
        let captionHeight = captionLabel.font.lineHeight.rounded(.up)
        let textWidth = bounds.width - Spacing.screenMargin * 2
        captionLabel.frame = CGRect(x: Spacing.screenMargin, y: ground.pathBottom + Spacing.large, width: textWidth, height: captionHeight)
        ground.artTop = subtitleLabel.frame.maxY + Spacing.extraSmall
        ground.artBottom = captionLabel.frame.minY - Spacing.extraSmall
        let recapHeight = (recapLabel.font.lineHeight * CGFloat(JourneyPlaybackView.recapLineCount)).rounded(.up)
        recapLabel.frame = CGRect(x: Spacing.screenMargin, y: captionLabel.frame.minY, width: textWidth, height: recapHeight)
        let counterCaptionHeight = counterCaptionLabel.font.lineHeight.rounded(.up)
        let counterHeight = counterLabel.font.lineHeight.rounded(.up)
        let columnWidth = showsDays ? textWidth / 2 : textWidth
        let counterTop = recapLabel.frame.maxY + Spacing.medium
        counterLabel.transform = .identity
        dayLabel.transform = .identity
        counterCaptionLabel.frame = CGRect(x: Spacing.screenMargin, y: counterTop, width: columnWidth, height: counterCaptionHeight)
        counterLabel.frame = CGRect(x: Spacing.screenMargin, y: counterCaptionLabel.frame.maxY, width: columnWidth, height: counterHeight)
        dayCaptionLabel.frame = CGRect(x: Spacing.screenMargin + columnWidth, y: counterTop, width: columnWidth, height: counterCaptionHeight)
        dayLabel.frame = CGRect(x: Spacing.screenMargin + columnWidth, y: dayCaptionLabel.frame.maxY, width: columnWidth, height: counterHeight)
        dateLabel.frame = CGRect(x: Spacing.screenMargin, y: counterLabel.frame.maxY + Spacing.small, width: textWidth, height: dateLabel.font.lineHeight.rounded(.up))
        update()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            stopDisplayLink()
        }
    }

    func play() {
        guard displayLink == nil, !hasFinished else { return }
        startTime = nil
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func skipToEnd() {
        elapsed = max(elapsed, duration)
        startTime = nil
        update()
    }

    func renderImage() -> UIImage {
        companionViews.forEach { $0.showFrame($0.sheet.forwardFrame) }
        counterLabel.transform = .identity
        dayLabel.transform = .identity
        sparkleViews.forEach { $0.isHidden = true }
        ballViews.forEach { $0.isHidden = true }
        let image = UIGraphicsImageRenderer(bounds: bounds).image { _ in
            drawHierarchy(in: bounds, afterScreenUpdates: true)
        }
        update()
        return image
    }

    func prepareForRecording() {
        isRecording = true
        onFinished = nil
        layoutIfNeeded()
    }

    func render(at time: CFTimeInterval, in context: CGContext) {
        elapsed = time
        startTime = nil
        update()
        for view in subviews.sorted(by: { $0.layer.zPosition < $1.layer.zPosition }) {
            bringSubviewToFront(view)
        }
        context.interpolationQuality = .none
        layer.render(in: context)
    }

    @objc fileprivate func tick(_ link: CADisplayLink) {
        let start = startTime ?? link.timestamp - elapsed
        startTime = start
        elapsed = link.timestamp - start
        update()
    }

    fileprivate func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    // MARK: Timeline

    fileprivate func findJoinStart(of index: Int) -> CFTimeInterval {
        return Timing.intro + Double(max(index, 0)) * joinInterval
    }

    fileprivate func findTurnTime(ofSpriteAt index: Int) -> CFTimeInterval {
        return stopEnd + Double(index) * Timing.turnStagger
    }

    fileprivate func findScrollDistance(at time: CFTimeInterval) -> CGFloat {
        let speed = Metrics.runSpeed * formation.pixelScale
        guard time > stopStart else { return speed * CGFloat(time) }
        let braking = CGFloat(min(time - stopStart, Timing.stopping))
        return speed * CGFloat(stopStart) + speed * (braking - braking * braking / (2 * CGFloat(Timing.stopping)))
    }

    fileprivate func findHopOffset(ofSpriteAt index: Int, at time: CFTimeInterval) -> CGFloat {
        let progress = (time - findTurnTime(ofSpriteAt: index)) / Timing.hop
        guard progress > 0, progress < 1 else { return 0 }
        return -CGFloat(sin(Double.pi * progress)) * Metrics.hopHeight * formation.pixelScale
    }

    fileprivate func update() {
        let time = min(elapsed, duration)
        let isRunning = time < stopEnd
        ground.scrollDistance = findScrollDistance(at: time)
        let sceneryTile = Metrics.sceneryTileWidth * formation.pixelScale
        ground.sceneryLength = (findScrollDistance(at: stopEnd) / CGFloat(max(ground.sceneries.count, 1)) / sceneryTile).rounded() * sceneryTile
        ground.elapsed = elapsed
        ground.setNeedsDisplay()
        weatherView.elapsed = elapsed
        weatherView.groundTop = ground.pathTop
        weatherView.groundBottom = ground.pathBottom
        if let weatherOverride {
            weatherView.weather = weatherOverride
            weatherView.weatherProgress = 1
        } else {
            let transition = ground.findWeatherTransition()
            weatherView.outgoingWeather = transition.from
            weatherView.weather = transition.to
            weatherView.weatherProgress = transition.progress
        }
        weatherView.setNeedsDisplay()

        let playerStep = player.sheet.stepFrames[Int(time * Timing.playerStepsPerSecond) % player.sheet.stepFrames.count]
        player.showFrame(isRunning ? playerStep : findPlayerPoseFrame(at: time))
        place(player, feet: formation.playerFeet, hop: player.sheet.ballRaisingFrames.isEmpty ? findHopOffset(ofSpriteAt: 0, at: time) : 0)

        for (index, view) in companionViews.enumerated() where formation.companionFeet.indices.contains(index) {
            let joinStart = findJoinStart(of: index)
            let landing = joinStart + Timing.ballFlight
            let slot = formation.companionFeet[index]
            view.isHidden = time < landing
            let stagger = Double(index) * Timing.companionStepStagger
            let step = view.sheet.stepFrames[Int((time + stagger) * Timing.companionStepsPerSecond) % view.sheet.stepFrames.count]
            view.showFrame(isRunning ? step : findStandingFrame(of: view, turnedAt: findTurnTime(ofSpriteAt: index + 1), stagger: stagger))
            view.transform = .identity
            place(view, feet: slot, hop: findHopOffset(ofSpriteAt: index + 1, at: time))
            popOut(view, progress: (time - landing) / Timing.ballPop)
            placeBall(ballViews[index], from: formation.playerFeet, to: slot, progress: (time - joinStart) / Timing.ballFlight)
            let sparkleProgress = findSparkleProgress(at: time, triggers: [landing, findTurnTime(ofSpriteAt: index + 1)])
            placeSparkle(sparkleViews[index], over: view, progress: sparkleProgress)
        }

        placeCrown(at: time)
        updateCounter(at: time)
        let joiningIndex = (0..<companions.count).last { findJoinStart(of: $0) <= time }
        captionLabel.text = joiningIndex.map { companions[$0].caption }
        captionLabel.alpha = time < stopStart ? 1 : max(0, 1 - CGFloat((time - stopStart) / Timing.fade))
        titleLabel.alpha = min(CGFloat(time / Timing.intro), 1)
        subtitleLabel.alpha = min(max(CGFloat((time - endCardStart) / Timing.fade), 0), 1)
        recapLabel.alpha = subtitleLabel.alpha

        if elapsed >= duration && !hasFinished {
            hasFinished = true
            if (companionViews.allSatisfy { $0.sheet.idleFrames.isEmpty }) {
                stopDisplayLink()
            }
            onFinished?()
        }
    }

    fileprivate func placeCrown(at time: CFTimeInterval) {
        guard let index = luckiestIndex, companionViews.indices.contains(index) else {
            crownView.isHidden = true
            return
        }
        let progress = (time - endCardStart) / Timing.crownDrop
        crownView.isHidden = progress < 0
        guard !crownView.isHidden else { return }
        let companion = companionViews[index]
        let scale = formation.pixelScale
        let size = CGSize(width: PlaybackCrownView.sizeInPixels.width * scale, height: PlaybackCrownView.sizeInPixels.height * scale)
        let headTop = companion.frame.minY + luckiestHeadTop.y * scale
        let headCenter = companion.frame.minX + luckiestHeadTop.x * scale
        let settled = CGFloat(min(progress, 1))
        let bounce = UIAccessibility.isReduceMotionEnabled ? 0 : abs(cos(.pi * 1.5 * settled)) * (1 - settled) * Metrics.crownDropHeight * scale
        crownView.pixelScale = scale
        crownView.frame = CGRect(x: headCenter - size.width / 2, y: headTop + Metrics.crownOverlap * scale - size.height - bounce, width: size.width, height: size.height)
        crownView.alpha = UIAccessibility.isReduceMotionEnabled ? settled : min(settled * 3, 1)
        crownView.layer.zPosition = companion.layer.zPosition + 2
    }

    fileprivate func popOut(_ view: OverworldSpriteView, progress: CFTimeInterval) {
        guard progress < 1, !UIAccessibility.isReduceMotionEnabled else { return }
        let clamped = CGFloat(max(progress, 0))
        let overshoot: CGFloat = 1.70158
        let backEased = 1 + (overshoot + 1) * pow(clamped - 1, 3) + overshoot * pow(clamped - 1, 2)
        let scale = max(Metrics.poppedStartScale + (1 - Metrics.poppedStartScale) * backEased, 0.01)
        view.transform = CGAffineTransform(translationX: 0, y: view.bounds.height * (1 - scale) / 2).scaledBy(x: scale, y: scale)
    }

    fileprivate func placeBall(_ ball: UIImageView, from playerFeet: CGPoint, to slot: CGPoint, progress: CFTimeInterval) {
        ball.isHidden = progress < 0 || progress >= 1 || ball.image == nil
        guard !ball.isHidden else { return }
        let scale = formation.pixelScale
        let size = Metrics.ballSizeInPixels * scale
        let t = CGFloat(progress)
        let start = CGPoint(x: playerFeet.x, y: playerFeet.y - player.bounds.height * 0.6)
        let end = CGPoint(x: slot.x, y: slot.y - size / 2)
        let center = CGPoint(x: start.x + (end.x - start.x) * t,
                             y: start.y + (end.y - start.y) * t - Metrics.ballArcHeight * scale * 4 * t * (1 - t))
        ball.transform = .identity
        ball.frame = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
        ball.transform = CGAffineTransform(rotationAngle: -t * .pi * 2 * Metrics.ballSpins)
        ball.layer.zPosition = max(playerFeet.y, slot.y) + 1
    }

    fileprivate func findArrival(of index: Int) -> CFTimeInterval {
        return findJoinStart(of: index) + Timing.joinTravel
    }

    fileprivate func updateCounter(at time: CFTimeInterval) {
        var counted = 0.0
        var day = 0.0
        var previousDay = 0
        for (index, companion) in companions.enumerated() {
            let windowStart = index == 0 ? 0 : findArrival(of: index - 1)
            let progress = min(max((time - windowStart) / (findArrival(of: index) - windowStart), 0), 1)
            counted += Double(companion.encounters) * progress
            let companionDay = max(companion.day ?? previousDay, previousDay)
            if progress > 0 {
                day = Double(previousDay) + Double(companionDay - previousDay) * progress
            }
            previousDay = companionDay
        }
        counterLabel.text = Int(counted.rounded()).grouped
        dayLabel.text = Int(day.rounded()).grouped
        dateLabel.text = makeDateText(onDay: max(Int(day.rounded()), 1), lastDay: previousDay, at: time)
        let latestArrival = (0..<companions.count).map(findArrival).last { $0 <= time }
        let popProgress = latestArrival.map { (time - $0) / Timing.counterPop } ?? 1
        let isPopping = popProgress < 1 && !UIAccessibility.isReduceMotionEnabled
        let scale = isPopping ? 1 + Metrics.counterPopScale * CGFloat(sin(Double.pi * popProgress)) : 1
        for label in [counterLabel, dayLabel] {
            label.transform = CGAffineTransform(scaleX: scale, y: scale)
            label.textColor = isPopping ? Color.accent : Color.textPrimary
        }
    }

    fileprivate func makeDateText(onDay day: Int, lastDay: Int, at time: CFTimeInterval) -> String? {
        guard let startDate = startDate, let current = Calendar.current.date(byAdding: .day, value: day - 1, to: startDate) else { return nil }
        guard time >= endCardStart, let last = Calendar.current.date(byAdding: .day, value: max(lastDay, 1) - 1, to: startDate) else { return monthFormatter.string(from: current) }
        let first = monthFormatter.string(from: startDate)
        let final = monthFormatter.string(from: last)
        return first == final ? first : "\(first) – \(final)"
    }

    fileprivate func findStandingFrame(of view: OverworldSpriteView, turnedAt turnTime: CFTimeInterval, stagger: CFTimeInterval) -> Int {
        let idleTime = elapsed - turnTime - Timing.hop
        guard displayLink != nil || isRecording, idleTime > 0, !view.sheet.idleFrames.isEmpty else { return view.sheet.forwardFrame }
        return view.sheet.idleFrames[Int((idleTime + stagger) * Timing.companionIdleStepsPerSecond) % view.sheet.idleFrames.count]
    }

    fileprivate func findSparkleProgress(at time: CFTimeInterval, triggers: [CFTimeInterval]) -> CGFloat? {
        return triggers.lazy.map { CGFloat((time - $0) / Timing.sparkle) }.first { $0 >= 0 && $0 < 1 }
    }

    fileprivate func placeSparkle(_ sparkle: PlaybackSparkleView, over sprite: OverworldSpriteView, progress: CGFloat?) {
        sparkle.isHidden = progress == nil || sprite.isHidden
        guard let progress = progress, !sparkle.isHidden else { return }
        let size = PlaybackSparkleView.sizeInPixels * formation.pixelScale
        sparkle.frame = CGRect(x: sprite.frame.midX - size / 2, y: sprite.frame.midY - size / 2, width: size, height: size)
        sparkle.layer.zPosition = sprite.layer.zPosition + 1
        sparkle.pixelScale = formation.pixelScale
        sparkle.progress = progress
    }

    fileprivate func findPlayerPoseFrame(at time: CFTimeInterval) -> Int {
        let raisingSteps = Int(((time - findTurnTime(ofSpriteAt: 0)) / Timing.ballRaiseStep).rounded(.down))
        guard raisingSteps > 0, !player.sheet.ballRaisingFrames.isEmpty else { return player.sheet.forwardFrame }
        return player.sheet.ballRaisingFrames[min(raisingSteps, player.sheet.ballRaisingFrames.count) - 1]
    }

    fileprivate func place(_ view: OverworldSpriteView, feet: CGPoint, hop: CGFloat) {
        let size = CGSize(width: view.sheet.frameSizeInPixels.width * formation.pixelScale, height: view.sheet.frameSizeInPixels.height * formation.pixelScale)
        view.frame = CGRect(x: feet.x - size.width / 2, y: feet.y - size.height + hop, width: size.width, height: size.height)
        view.layer.zPosition = feet.y
    }

    // MARK: Formation

    fileprivate static func makeFormation(in bounds: CGRect, companions: [Companion]) -> Formation {
        let screenScale = UIScreen.main.scale
        let preferredScales = Metrics.pixelScales.filter { $0 >= Metrics.smallestPreferredPixelScale }
        let smallScales = Metrics.pixelScales.filter { $0 < Metrics.smallestPreferredPixelScale }
        let candidates = [preferredScales, smallScales].flatMap { scales in
            (1...Metrics.maximumLanes).flatMap { laneCount in scales.map { ($0, laneCount) } }
        }
        var fallback = Formation()
        for (scale, laneCount) in candidates {
            let formation = makeFormation(in: bounds, companions: companions, pixelScale: (scale * screenScale).rounded() / screenScale, laneCount: laneCount)
            fallback = formation
            let leftmost = zip(formation.companionFeet, companions).map { feet, companion in feet.x - findHalfWidth(of: companion.sheet) * formation.pixelScale }.min() ?? 0
            if leftmost >= Spacing.screenMargin {
                return formation
            }
        }
        return fallback
    }

    fileprivate static func makeFormation(in bounds: CGRect, companions: [Companion], pixelScale: CGFloat, laneCount: Int) -> Formation {
        let laneGap = Metrics.laneGap * pixelScale
        let frontLaneY = (bounds.midY + CGFloat(laneCount - 1) * laneGap / 2).rounded()
        let playerFeet = CGPoint(x: (bounds.width - Spacing.screenMargin - Metrics.playerHalfWidth * pixelScale).rounded(), y: frontLaneY)
        var laneCursors = (0..<laneCount).map { lane in playerFeet.x - (lane % 2 == 1 ? Metrics.companionSpacing * pixelScale / 2 : 0) }
        let companionFeet = companions.enumerated().map { index, companion -> CGPoint in
            let lane = index % laneCount
            laneCursors[lane] -= findSpacing(of: companion.sheet) * pixelScale
            return CGPoint(x: laneCursors[lane].rounded(), y: frontLaneY - CGFloat(lane) * laneGap)
        }
        return Formation(pixelScale: pixelScale, laneCount: laneCount, playerFeet: playerFeet, companionFeet: companionFeet)
    }

    fileprivate static func isLarge(_ sheet: OverworldSheet) -> Bool {
        return sheet.frameSizeInPixels.width > 32
    }

    fileprivate static func findSpacing(of sheet: OverworldSheet) -> CGFloat {
        return isLarge(sheet) ? Metrics.largeCompanionSpacing : Metrics.companionSpacing
    }

    fileprivate static func findHalfWidth(of sheet: OverworldSheet) -> CGFloat {
        return isLarge(sheet) ? Metrics.largeCompanionHalfWidth : Metrics.companionHalfWidth
    }
}
