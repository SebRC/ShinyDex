import UIKit

final class JourneyPlaybackView: UIView {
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
        static let ballSizeInPixels: CGFloat = 12
        static let ballArcHeight: CGFloat = 36
        static let ballSpins: CGFloat = 1.5
        static let poppedStartScale: CGFloat = 0.2
        static let crownOverlap: CGFloat = 1
        static let headMinimumCoverage = 6
        static let crownDropHeight: CGFloat = 14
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

    fileprivate var joinInterval: CFTimeInterval {
        return min(max(Timing.joiningBudget / Double(max(companions.count, 1)), Timing.shortestJoinInterval), Timing.longestJoinInterval)
    }

    fileprivate var stopStart: CFTimeInterval {
        return findJoinStart(of: companions.count - 1) + Timing.joinTravel + Timing.runAfterLastJoin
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

    init(title: String, subtitle: String, player: OverworldSheet, companions: [Companion], recap: String? = nil, startDate: Date? = nil, scenery: OverworldSprites.SceneryArt = OverworldSprites.SceneryArt(),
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
        ground.art = scenery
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
        ground.elapsed = elapsed
        ground.setNeedsDisplay()
        weatherView.elapsed = elapsed
        weatherView.groundTop = ground.pathTop
        weatherView.groundBottom = ground.pathBottom
        weatherView.weather = weatherOverride ?? ground.art.weather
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

final class PlaybackCrownView: UIView {
    fileprivate static let rows = [
        "x...x...x",
        "xx.xox.xx",
        "xxxxxxxxx",
        "xhxhxhxhx",
        "xxxxxxxxx"
    ]
    static let sizeInPixels = CGSize(width: rows[0].count, height: rows.count)

    var pixelScale: CGFloat = 1 {
        didSet {
            setNeedsDisplay()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isHidden = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        for (row, line) in PlaybackCrownView.rows.enumerated() {
            for (column, mark) in line.enumerated() where mark != "." {
                (mark == "o" ? Color.danger : mark == "h" ? Color.Orange200 : Color.accent).setFill()
                context.fill(CGRect(x: CGFloat(column) * pixelScale, y: CGFloat(row) * pixelScale, width: pixelScale, height: pixelScale))
            }
        }
    }
}

final class PlaybackSparkleView: UIView {
    static let sizeInPixels: CGFloat = 44
    fileprivate static let starAngles: [CGFloat] = [20, 95, 160, 215, 290, 340]
    fileprivate static let innerRadius: CGFloat = 6
    fileprivate static let outerRadius: CGFloat = 19
    fileprivate static let longestArm: CGFloat = 3
    fileprivate static let fadeStart: CGFloat = 0.7

    var pixelScale: CGFloat = 1
    var progress: CGFloat = 0 {
        didSet {
            setNeedsDisplay()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isHidden = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let pixel = max(pixelScale.rounded(), 1)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = (PlaybackSparkleView.innerRadius + (PlaybackSparkleView.outerRadius - PlaybackSparkleView.innerRadius) * progress) * pixelScale
        let arm = (sin(.pi * progress) * PlaybackSparkleView.longestArm).rounded()
        let alpha = progress < PlaybackSparkleView.fadeStart ? 1 : (1 - progress) / (1 - PlaybackSparkleView.fadeStart)
        for (index, degrees) in PlaybackSparkleView.starAngles.enumerated() {
            let angle = degrees * .pi / 180
            let color = index.isMultiple(of: 2) ? Color.textPrimary : Color.accent
            color.withAlphaComponent(alpha).setFill()
            let snapped = CGPoint(x: ((center.x + cos(angle) * radius) / pixel).rounded() * pixel, y: ((center.y + sin(angle) * radius) / pixel).rounded() * pixel)
            context.fill(CGRect(x: snapped.x, y: snapped.y, width: pixel, height: pixel))
            guard arm > 0 else { continue }
            context.fill(CGRect(x: snapped.x - arm * pixel, y: snapped.y, width: arm * pixel * 2 + pixel, height: pixel))
            context.fill(CGRect(x: snapped.x, y: snapped.y - arm * pixel, width: pixel, height: arm * pixel * 2 + pixel))
        }
    }
}

final class PlaybackGroundView: UIView {
    fileprivate static let tileSize: CGFloat = 16
    fileprivate static let tuftSize: CGFloat = 3
    fileprivate static let farTreeParallax: CGFloat = 0.5
    fileprivate static let farTreeRise: CGFloat = 10
    fileprivate static let farTreeAlpha: CGFloat = 0.45
    fileprivate static let denseFarTreeAlpha: CGFloat = 0.7
    fileprivate static let denseFarTreeRise: CGFloat = 20
    fileprivate static let denseTreeShadeAlpha: CGFloat = 0.5

    fileprivate static let spriteTreeOverlap: CGFloat = 10
    fileprivate static let spriteTreeRootDepth: CGFloat = 2
    fileprivate static let treeRootsInBackdrop: CGFloat = 11

    var pixelScale: CGFloat = 1
    var pathTop: CGFloat = 0
    var pathBottom: CGFloat = 0
    var scrollDistance: CGFloat = 0
    var elapsed: CFTimeInterval = 0
    var art = OverworldSprites.SceneryArt()

    fileprivate var treeImages: [UIImage] {
        return art.trees
    }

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
        drawScenery(in: context)
    }

    fileprivate func drawScenery(in context: CGContext) {
        let tile = PlaybackGroundView.tileSize * pixelScale
        let line = max(pixelScale.rounded(), 1)
        context.interpolationQuality = .none
        let treeLine = pathTop - findBackdropHeight() + (art.backdrop == nil ? line : PlaybackGroundView.treeRootsInBackdrop * pixelScale)
        if art.backdrop != nil {
            drawTreeRows(in: context, groundLine: treeLine)
        }
        drawBackdrop(in: context)
        if art.backdrop == nil {
            drawTreeRows(in: context, groundLine: treeLine)
        }

        drawBackdropBottomEdge()
        drawBackdropProps(in: context, line: line)
        if let path = art.path {
            drawTiles(path, in: CGRect(x: 0, y: pathTop, width: bounds.width, height: pathBottom - pathTop), offset: scrollDistance)
            drawBelowPath(in: context)
            drawStrip(art.pathTopEdge, centeredOn: pathTop, offset: scrollDistance)
            drawStrip(art.pathBottomEdge, centeredOn: pathBottom, offset: scrollDistance)
            drawPathEdgeProps(in: context)
            return
        }
        Color.surface.setFill()
        context.fill(CGRect(x: 0, y: pathTop, width: bounds.width, height: pathBottom - pathTop))
        Color.separator.setFill()
        context.fill(CGRect(x: 0, y: pathTop, width: bounds.width, height: line))
        context.fill(CGRect(x: 0, y: pathBottom - line, width: bounds.width, height: line))

        let firstTile = Int((scrollDistance / tile).rounded(.down))
        let lastTile = firstTile + Int((bounds.width / tile).rounded(.up)) + 1
        for worldTile in firstTile...lastTile {
            let x = (CGFloat(worldTile) * tile - scrollDistance).rounded()
            Color.surfaceRaised.setFill()
            context.fill(CGRect(x: x, y: pathTop + line, width: line, height: pathBottom - pathTop - line * 2))
            let pattern = (worldTile &* 2654435761) & 0xFFFF
            if treeImages.isEmpty && art.backdrop == nil && pattern % 3 == 0 {
                drawTuft(in: context, at: CGPoint(x: x + tile / 2, y: pathTop - tile / 2))
            }
            if pattern % 5 == 1 {
                drawTuft(in: context, at: CGPoint(x: x + tile / 3, y: pathBottom + tile / 2))
            }
        }
    }

    fileprivate func drawTreeRows(in context: CGContext, groundLine: CGFloat) {
        let farRise = art.treesAreDense ? PlaybackGroundView.denseFarTreeRise : PlaybackGroundView.farTreeRise
        drawTreeRow(in: context, scroll: scrollDistance * PlaybackGroundView.farTreeParallax, bottom: groundLine - farRise * pixelScale,
                    alpha: art.treesAreDense ? PlaybackGroundView.denseFarTreeAlpha : PlaybackGroundView.farTreeAlpha, seed: 7)
        drawTreeRow(in: context, scroll: scrollDistance, bottom: groundLine, alpha: 1, seed: 0)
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
                let x = (CGFloat(column) * tile - offset).rounded()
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
                let x = (CGFloat(column) * tile - offset + jitter.x * pixelScale).rounded()
                let centeredY = band.minY + CGFloat(row) * tile + (tile - size.height) / 2 + jitter.y * pixelScale
                let y = min(max(centeredY, band.minY), band.maxY - size.height).rounded()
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
        guard let edge = art.backdropBottomEdge else { return }
        let height = edge.size.height * edge.scale * pixelScale
        drawTiles(edge, in: CGRect(x: 0, y: pathTop - height + pixelScale, width: bounds.width, height: height), offset: scrollDistance)
    }

    fileprivate func drawStrip(_ strip: UIImage?, centeredOn y: CGFloat, offset: CGFloat) {
        guard let strip = strip else { return }
        let height = strip.size.height * strip.scale * pixelScale
        drawTiles(strip, in: CGRect(x: 0, y: (y - height / 2).rounded(), width: bounds.width, height: height), offset: offset)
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
            let x = (CGFloat(slot) * step - scroll + CGFloat(pattern % 7) * pixelScale).rounded()
            prop.draw(in: CGRect(x: x, y: pathTop + line - size.height, width: size.width, height: size.height))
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
            let x = (CGFloat(slot) * tile - scrollDistance).rounded()
            let y = (pattern & 1) == 0 ? pathTop : pathBottom - size.height
            prop.draw(in: CGRect(x: x, y: y, width: size.width, height: size.height))
        }
    }

    fileprivate func drawTiles(_ image: UIImage, in rect: CGRect, offset: CGFloat) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let size = CGSize(width: image.size.width * image.scale * pixelScale, height: image.size.height * image.scale * pixelScale)
        guard size.width > 0, size.height > 0 else { return }
        context.saveGState()
        context.clip(to: rect)
        let startX = -(offset.truncatingRemainder(dividingBy: size.width) + size.width).truncatingRemainder(dividingBy: size.width)
        var y = rect.minY
        while y < rect.maxY {
            var x = startX.rounded()
            while x < rect.maxX {
                image.draw(in: CGRect(x: x, y: y, width: size.width, height: size.height))
                x += size.width
            }
            y += size.height
        }
        context.restoreGState()
    }

    // MARK: Trees

    fileprivate func drawTreeRow(in context: CGContext, scroll: CGFloat, bottom: CGFloat, alpha: CGFloat, seed: Int) {
        guard !treeImages.isEmpty else { return }
        drawSpriteTreeRow(treeImages, in: context, scroll: scroll, bottom: bottom, alpha: alpha, seed: seed)
    }

    fileprivate func drawSpriteTreeRow(_ trees: [UIImage], in context: CGContext, scroll: CGFloat, bottom: CGFloat, alpha: CGFloat, seed: Int) {
        let widest = trees.map { $0.size.width * $0.scale }.max() ?? 0
        let step = (widest - PlaybackGroundView.spriteTreeOverlap) * pixelScale
        guard step > 0 else { return }
        let first = Int((scroll / step).rounded(.down)) - 1
        let last = first + Int((bounds.width / step).rounded(.up)) + 2
        context.interpolationQuality = .none
        for slot in first...last {
            let pattern = ((slot &+ seed) &* 2654435761) & 0xFFFF
            guard art.treesAreDense || pattern % 5 != 0 else { continue }
            let tree = trees[(pattern >> 9) % trees.count]
            let size = CGSize(width: tree.size.width * tree.scale * pixelScale, height: tree.size.height * tree.scale * pixelScale)
            let x = (CGFloat(slot) * step - scroll).rounded()
            let y = bottom + PlaybackGroundView.spriteTreeRootDepth * pixelScale - size.height
            tree.draw(in: CGRect(x: x, y: y, width: size.width, height: size.height), blendMode: .normal, alpha: alpha)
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

final class PlaybackWeatherView: UIView {
    fileprivate static let particleCounts: [OverworldSprites.Weather: Int] = [.snow: 70, .leaves: 30, .rain: 90, .fireflies: 26]
    fileprivate static let rainTint: CGFloat = 0.18
    fileprivate static let leafColors: [UIColor] = [Color.Orange500, Color.Orange200, Color.danger]

    var pixelScale: CGFloat = 1
    var elapsed: CFTimeInterval = 0
    var weather = OverworldSprites.Weather.clear
    var groundTop: CGFloat = 0
    var groundBottom: CGFloat = 0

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
        guard let context = UIGraphicsGetCurrentContext(), weather != .clear else { return }
        let time = CGFloat(elapsed)
        let pixel = max(pixelScale.rounded(), 1)
        let count = PlaybackWeatherView.particleCounts[weather] ?? 0
        if weather == .rain {
            Color.background.withAlphaComponent(PlaybackWeatherView.rainTint).setFill()
            context.fill(bounds)
        }
        for index in 0..<count {
            let seedX = CGFloat((index &* 2654435761) & 0xFFFF) / 65535
            let seedY = CGFloat((index &* 2246822519) & 0xFFFF) / 65535
            let seedSpeed = CGFloat((index &* 3266489917) & 0xFF) / 255
            switch weather {
            case .snow:
                let y = wrap(seedY * bounds.height + time * pixel * (14 + 10 * seedSpeed), bounds.height)
                let x = wrap(seedX * bounds.width + sin(time * 1.3 + seedY * 9) * pixel * 4 + time * pixel * 3, bounds.width)
                let size = seedSpeed > 0.6 ? pixel * 2 : pixel
                Color.textPrimary.withAlphaComponent(0.85).setFill()
                context.fill(CGRect(x: snap(x, pixel), y: snap(y, pixel), width: size, height: size))
            case .leaves:
                let y = wrap(seedY * bounds.height + time * pixel * (9 + 6 * seedSpeed), bounds.height)
                let x = wrap(seedX * bounds.width + sin(time * 1.8 + seedY * 7) * pixel * 10 - time * pixel * 6, bounds.width)
                let flip = sin(time * 4 + seedX * 11) > 0
                PlaybackWeatherView.leafColors[index % PlaybackWeatherView.leafColors.count].setFill()
                context.fill(CGRect(x: snap(x, pixel), y: snap(y, pixel), width: pixel * (flip ? 3 : 2), height: pixel * (flip ? 2 : 3)))
            case .rain:
                let y = wrap(seedY * bounds.height + time * pixel * (90 + 40 * seedSpeed), bounds.height)
                let x = wrap(seedX * bounds.width - time * pixel * 18, bounds.width)
                Color.textTertiary.withAlphaComponent(0.6).setFill()
                for step in 0..<4 {
                    context.fill(CGRect(x: snap(x - CGFloat(step) * pixel / 2, pixel), y: snap(y - CGFloat(step) * pixel * 2, pixel), width: pixel, height: pixel * 2))
                }
            case .fireflies:
                let band = max(groundBottom - groundTop, pixel)
                let x = wrap(seedX * bounds.width + sin(time * 0.7 + seedY * 13) * pixel * 12, bounds.width)
                let y = groundTop - band * 0.6 + seedY * band * 1.4 + cos(time * 0.9 + seedX * 17) * pixel * 6
                let glow = max(sin(time * (1.5 + seedSpeed) + seedX * 23), 0)
                guard glow > 0.1 else { continue }
                Color.Orange200.withAlphaComponent(glow * 0.3).setFill()
                context.fill(CGRect(x: snap(x, pixel) - pixel, y: snap(y, pixel) - pixel, width: pixel * 4, height: pixel * 4))
                Color.Orange200.withAlphaComponent(glow).setFill()
                context.fill(CGRect(x: snap(x, pixel), y: snap(y, pixel), width: pixel * 2, height: pixel * 2))
            case .clear:
                break
            }
        }
    }

    fileprivate func wrap(_ value: CGFloat, _ length: CGFloat) -> CGFloat {
        guard length > 0 else { return 0 }
        let remainder = value.truncatingRemainder(dividingBy: length)
        return remainder < 0 ? remainder + length : remainder
    }

    fileprivate func snap(_ value: CGFloat, _ pixel: CGFloat) -> CGFloat {
        return (value / pixel).rounded() * pixel
    }
}
