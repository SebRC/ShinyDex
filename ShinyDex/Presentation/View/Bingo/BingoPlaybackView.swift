import UIKit

final class BingoPlaybackView: UIView, RecordablePlayback {
    struct Square {
        let sprite: UIImage?
    }

    struct Find {
        let squareIndex: Int
        let caption: String
        let completedLines: [[Int]]
        let completesBoard: Bool
        var encounters = 0
        var isLuckiest = false

        var isCelebrated: Bool {
            return completesBoard || !completedLines.isEmpty
        }

        var isMajorCelebration: Bool {
            return completesBoard || completedLines.count > 1
        }

        var celebrationLength: CFTimeInterval {
            guard isCelebrated else { return 0 }
            return isMajorCelebration ? Timing.majorCelebration : Timing.celebration
        }
    }

    fileprivate enum Timing {
        static let intro: CFTimeInterval = 0.7
        static let pop: CFTimeInterval = 0.4
        static let findingBudget: CFTimeInterval = 10
        static let shortestInterval: CFTimeInterval = 0.5
        static let longestInterval: CFTimeInterval = 1.1
        static let celebration: CFTimeInterval = 1.1
        static let majorCelebration: CFTimeInterval = 1.7
        static let bannerRise: CFTimeInterval = 0.12
        static let bannerSettle: CFTimeInterval = 0.5
        static let glow: CFTimeInterval = 0.9
        static let majorGlow: CFTimeInterval = 1.6
        static let sparkleWaveGap: CFTimeInterval = 0.3
        static let lineSweepStep: CFTimeInterval = 0.08
        static let outro: CFTimeInterval = 0.8
        static let recordedEndHold: CFTimeInterval = 2.5
        static let burst: CFTimeInterval = 0.7
        static let crownDrop: CFTimeInterval = 0.45
        static let counterPop: CFTimeInterval = 0.4
    }

    fileprivate enum Metrics {
        static let squareSpacing: CGFloat = 6
        static let largestBoardSide: CGFloat = 520
        static let unfoundSpriteAlpha: CGFloat = 0.18
        static let popOvershoot: CGFloat = 1.18
        static let celebrationPulse: CGFloat = 0.08
        static let spriteInset: CGFloat = 2
        static let borderWidth: CGFloat = 2
        static let burstPixelsPerSquare: CGFloat = 40
        static let crownPixelsPerSquare: CGFloat = 18
        static let crownTilt: CGFloat = .pi / 7
        static let crownDropHeight: CGFloat = 14
        static let counterPopScale: CGFloat = 0.3
        static let bannerPop: CGFloat = 1.15
        static let majorBannerPop: CGFloat = 1.3
        static let bannerStartScale: CGFloat = 0.6
        static let bannerGlowRadius: CGFloat = 10
        static let majorBannerGlowRadius: CGFloat = 18
        static let majorBannerGlowOpacity: Float = 1
        static let bannerGlowOpacity: Float = 0.7
        static let sparkles = 14
        static let majorSparkles = 46
    }

    var onFinished: (() -> Void)?

    fileprivate let squares: [Square]
    fileprivate let finds: [Find]
    fileprivate let side: Int
    fileprivate let squareViews: [UIView]
    fileprivate let spriteViews: [UIImageView]
    fileprivate let findStarts: [CFTimeInterval]
    fileprivate let findIndexBySquare: [Int: Int]
    fileprivate let lineTimeBySquare: [Int: CFTimeInterval]
    fileprivate let titleLabel = UILabel(style: .title2, weight: .bold, color: Color.textPrimary)
    fileprivate let subtitleLabel = UILabel(style: .subheadline, weight: .semibold, color: Color.accent)
    fileprivate let captionLabel = UILabel(style: .footnote, weight: .semibold, color: Color.textSecondary)
    fileprivate let counterCaptionLabel = UILabel(style: .caption1, weight: .semibold, color: Color.textTertiary)
    fileprivate let counterLabel = UILabel(style: .title1, weight: .bold, color: Color.textPrimary)
    fileprivate let encountersCaptionLabel = UILabel(style: .caption1, weight: .semibold, color: Color.textTertiary)
    fileprivate let encountersLabel = UILabel(style: .title1, weight: .bold, color: Color.textPrimary)
    fileprivate let crownView = PlaybackCrownView()
    fileprivate let luckiestIndex: Int?
    fileprivate let recap: String?
    fileprivate let bannerView = UIView()
    fileprivate let bannerLabel = UILabel(style: .title2, weight: .heavy, color: Color.accent)
    fileprivate let sparkleBurstView = BingoSparkleBurstView()
    fileprivate var preparedSparklesFor: Int?
    fileprivate let footerLabel = UILabel(style: .caption2, weight: .semibold, color: Color.textQuaternary)
    fileprivate let burstView = PlaybackShinyBurstView()
    fileprivate var boardFrame = CGRect.zero
    fileprivate var squareLength: CGFloat = 0
    fileprivate var displayLink: CADisplayLink?
    fileprivate var startTime: CFTimeInterval?
    fileprivate var elapsed: CFTimeInterval = 0
    fileprivate var hasFinished = false
    fileprivate var isRecording = false

    var recordingDuration: CFTimeInterval {
        return duration + Timing.recordedEndHold
    }

    fileprivate var crownStart: CFTimeInterval {
        guard let lastStart = findStarts.last, let last = finds.last else { return Timing.intro }
        return lastStart + Timing.pop + last.celebrationLength
    }

    fileprivate var duration: CFTimeInterval {
        return crownStart + (luckiestIndex == nil ? 0 : Timing.crownDrop) + Timing.outro
    }

    init(title: String, subtitle: String, side: Int, squares: [Square], finds: [Find], recap: String? = nil) {
        self.squares = squares
        self.finds = finds
        self.side = side
        squareViews = squares.map { _ in UIView() }
        spriteViews = squares.map { square in
            let sprite = UIImageView(image: square.sprite)
            sprite.contentMode = .scaleAspectFit
            sprite.layer.magnificationFilter = .nearest
            return sprite
        }
        findStarts = BingoPlaybackView.makeFindStarts(for: finds)
        findIndexBySquare = Dictionary(finds.enumerated().map { ($1.squareIndex, $0) }, uniquingKeysWith: { first, _ in first })
        lineTimeBySquare = BingoPlaybackView.makeLineTimes(for: finds, starts: findStarts)
        luckiestIndex = finds.firstIndex { $0.isLuckiest }
        self.recap = recap
        super.init(frame: .zero)
        backgroundColor = Color.background
        clipsToBounds = true
        titleLabel.text = title
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        subtitleLabel.text = subtitle
        subtitleLabel.textAlignment = .center
        captionLabel.textAlignment = .center
        counterCaptionLabel.text = "FOUND"
        counterCaptionLabel.textAlignment = .center
        counterLabel.font = UIFont.make(.title1, weight: .bold, monospacedDigits: true)
        counterLabel.textAlignment = .center
        encountersCaptionLabel.text = "ENCOUNTERS"
        encountersCaptionLabel.textAlignment = .center
        encountersLabel.font = UIFont.make(.title1, weight: .bold, monospacedDigits: true)
        encountersLabel.textAlignment = .center
        bannerLabel.textAlignment = .center
        bannerLabel.backgroundColor = Color.accentSubtle
        bannerLabel.layer.masksToBounds = true
        bannerView.layer.shadowColor = Color.accent.cgColor
        bannerView.layer.shadowOffset = .zero
        bannerView.layer.shadowOpacity = 0
        bannerView.addSubview(bannerLabel)
        footerLabel.text = "ShinyDex"
        for (squareView, sprite) in zip(squareViews, spriteViews) {
            squareView.layer.cornerRadius = CornerRadius.standard
            squareView.layer.borderWidth = Metrics.borderWidth
            squareView.clipsToBounds = true
            squareView.addSubview(sprite)
            addSubview(squareView)
        }
        addSubview(burstView)
        addSubview(crownView)
        [captionLabel, counterCaptionLabel, counterLabel, encountersCaptionLabel, encountersLabel, bannerView, sparkleBurstView].forEach(addSubview)
        addAutoLayoutSubviews(titleLabel, subtitleLabel, footerLabel)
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
        accessibilityLabel = "Bingo playback"
        accessibilityValue = ([title, subtitle] + finds.map { $0.caption } + [recap].compactMap { $0 }).joined(separator: ", ")
        update()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let textWidth = bounds.width - Spacing.screenMargin * 2
        let captionHeight = captionLabel.font.lineHeight.rounded(.up)
        let counterCaptionHeight = counterCaptionLabel.font.lineHeight.rounded(.up)
        let counterHeight = counterLabel.font.lineHeight.rounded(.up)
        let belowBoard = Spacing.large + captionHeight + Spacing.large + counterCaptionHeight + counterHeight
        let top = subtitleLabel.frame.maxY + Spacing.large
        let bottom = footerLabel.frame.minY - Spacing.large
        let boardSide = max(min(textWidth, bottom - top - belowBoard, Metrics.largestBoardSide), 0)
        let centeredTop = top + max((bottom - top - boardSide - belowBoard) / 2, 0)
        boardFrame = CGRect(x: (bounds.width - boardSide) / 2, y: centeredTop.rounded(), width: boardSide, height: boardSide)
        let totalSpacing = Metrics.squareSpacing * CGFloat(side - 1)
        squareLength = floor((boardSide - totalSpacing) / CGFloat(max(side, 1)))
        for (index, squareView) in squareViews.enumerated() {
            squareView.transform = .identity
            let row = index / side
            let column = index % side
            squareView.frame = CGRect(x: boardFrame.minX + CGFloat(column) * (squareLength + Metrics.squareSpacing),
                                      y: boardFrame.minY + CGFloat(row) * (squareLength + Metrics.squareSpacing), width: squareLength, height: squareLength)
            spriteViews[index].transform = .identity
            spriteViews[index].frame = squareView.bounds.insetBy(dx: Metrics.spriteInset, dy: Metrics.spriteInset)
        }
        let boardBottom = boardFrame.minY + CGFloat(side) * squareLength + totalSpacing
        captionLabel.frame = CGRect(x: Spacing.screenMargin, y: boardBottom + Spacing.large, width: textWidth, height: captionHeight)
        let columnWidth = textWidth / 2
        counterLabel.transform = .identity
        encountersLabel.transform = .identity
        let counterTop = captionLabel.frame.maxY + Spacing.large
        counterCaptionLabel.frame = CGRect(x: Spacing.screenMargin, y: counterTop, width: columnWidth, height: counterCaptionHeight)
        counterLabel.frame = CGRect(x: Spacing.screenMargin, y: counterCaptionLabel.frame.maxY, width: columnWidth, height: counterHeight)
        encountersCaptionLabel.frame = CGRect(x: Spacing.screenMargin + columnWidth, y: counterTop, width: columnWidth, height: counterCaptionHeight)
        encountersLabel.frame = CGRect(x: Spacing.screenMargin + columnWidth, y: encountersCaptionLabel.frame.maxY, width: columnWidth, height: counterHeight)
        bannerView.transform = .identity
        sparkleBurstView.frame = bounds
        preparedSparklesFor = nil
        let bannerHeight = (bannerLabel.font.lineHeight + Spacing.medium * 2).rounded(.up)
        let bannerWidth = min(textWidth, max(boardSide * 0.8, bannerHeight * 4))
        bannerView.frame = CGRect(x: (bounds.width - bannerWidth) / 2, y: boardFrame.minY + (boardBottom - boardFrame.minY - bannerHeight) / 2,
                                   width: bannerWidth, height: bannerHeight)
        bannerLabel.frame = bannerView.bounds
        bannerLabel.layer.cornerRadius = CornerRadius.capsule(height: bannerHeight)
        bannerView.layer.shadowPath = UIBezierPath(roundedRect: bannerView.bounds, cornerRadius: bannerLabel.layer.cornerRadius).cgPath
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
        let image = UIGraphicsImageRenderer(bounds: bounds).image { _ in
            drawHierarchy(in: bounds, afterScreenUpdates: true)
        }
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

    fileprivate static func makeFindStarts(for finds: [Find]) -> [CFTimeInterval] {
        let interval = min(max(Timing.findingBudget / Double(max(finds.count, 1)), Timing.shortestInterval), Timing.longestInterval)
        var next = Timing.intro
        return finds.map { find in
            defer { next += interval + find.celebrationLength }
            return next
        }
    }

    fileprivate static func makeLineTimes(for finds: [Find], starts: [CFTimeInterval]) -> [Int: CFTimeInterval] {
        var times = [Int: CFTimeInterval]()
        for (find, start) in zip(finds, starts) {
            let step = find.isMajorCelebration ? Timing.lineSweepStep : 0
            for line in find.completedLines {
                for (position, index) in line.enumerated() {
                    let time = start + Timing.pop + Double(position) * step
                    times[index] = min(times[index] ?? time, time)
                }
            }
        }
        return times
    }

    fileprivate func findLatestFind(at time: CFTimeInterval) -> Int? {
        return findStarts.lastIndex { $0 <= time }
    }

    // MARK: Drawing

    fileprivate func update() {
        let latest = findLatestFind(at: elapsed)
        for index in squares.indices {
            updateSquare(at: index)
        }
        updateBurst(latest: latest)
        updateBanner(latest: latest)
        let foundCount = findStarts.filter { $0 + Timing.pop / 2 <= elapsed }.count
        counterLabel.text = "\(foundCount) / \(squares.count)"
        updateEncounters()
        updateCrown()
        let showsRecap = recap != nil && elapsed >= crownStart
        let latestArrived = finds.indices.last { findArrival(of: $0) <= elapsed }
        captionLabel.text = showsRecap ? recap : latestArrived.map { finds[$0].caption } ?? (finds.isEmpty ? "No shinies linked yet" : nil)
        captionLabel.textColor = showsRecap ? Color.accent : Color.textSecondary
        if elapsed >= duration, !hasFinished {
            hasFinished = true
            stopDisplayLink()
            onFinished?()
        }
    }

    fileprivate func updateSquare(at index: Int) {
        let squareView = squareViews[index]
        let sprite = spriteViews[index]
        let isFilled = squares[index].sprite != nil
        let findIndex = findIndexBySquare[index]
        let popProgress = findIndex.map { CGFloat(min(max((elapsed - findStarts[$0]) / Timing.pop, 0), 1)) }
        let hasAppeared = (popProgress ?? 0) > 0
        sprite.isHidden = !isFilled
        sprite.alpha = hasAppeared ? 1 : Metrics.unfoundSpriteAlpha
        let spriteScale = hasAppeared ? BingoPlaybackView.makePopScale(progress: popProgress ?? 1) : 1
        sprite.transform = CGAffineTransform(scaleX: spriteScale, y: spriteScale)
        let lineTime = lineTimeBySquare[index]
        let isInLine = lineTime.map { elapsed >= $0 } ?? false
        squareView.backgroundColor = isInLine ? Color.accentSubtle : Color.surface
        squareView.layer.borderColor = (hasAppeared ? Color.accent : Color.surfaceRaised).cgColor
        let pulse = lineTime.map { BingoPlaybackView.makePulse(progress: CGFloat((elapsed - $0) / Timing.celebration)) } ?? 0
        squareView.transform = CGAffineTransform(scaleX: 1 + pulse, y: 1 + pulse)
    }

    fileprivate func updateBurst(latest: Int?) {
        guard let latest = latest, squareLength > 0 else {
            burstView.isHidden = true
            return
        }
        let progress = CGFloat((elapsed - findStarts[latest]) / Timing.burst)
        guard progress >= 0, progress < 1 else {
            burstView.isHidden = true
            return
        }
        let pixelScale = max((squareLength / Metrics.burstPixelsPerSquare).rounded(), 1)
        let length = PlaybackShinyBurstView.sizeInPixels * pixelScale
        burstView.pixelScale = pixelScale
        burstView.bounds = CGRect(x: 0, y: 0, width: length, height: length)
        burstView.center = squareViews[finds[latest].squareIndex].center
        burstView.isHidden = false
        burstView.progress = progress
    }

    fileprivate func findArrival(of index: Int) -> CFTimeInterval {
        return findStarts[index] + Timing.pop / 2
    }

    fileprivate func updateEncounters() {
        var counted = 0.0
        for (index, find) in finds.enumerated() {
            let windowStart = index == 0 ? 0 : findArrival(of: index - 1)
            let progress = min(max((elapsed - windowStart) / (findArrival(of: index) - windowStart), 0), 1)
            counted += Double(find.encounters) * progress
        }
        encountersLabel.text = Int(counted.rounded()).grouped
        let latestArrival = finds.indices.map(findArrival).last { $0 <= elapsed }
        let popProgress = latestArrival.map { (elapsed - $0) / Timing.counterPop } ?? 1
        let isPopping = popProgress < 1 && !UIAccessibility.isReduceMotionEnabled
        let scale = isPopping ? 1 + Metrics.counterPopScale * CGFloat(sin(Double.pi * popProgress)) : 1
        for label in [counterLabel, encountersLabel] {
            label.transform = CGAffineTransform(scaleX: scale, y: scale)
            label.textColor = isPopping ? Color.accent : Color.textPrimary
        }
    }

    fileprivate func updateCrown() {
        guard let luckiestIndex = luckiestIndex, squareLength > 0 else {
            crownView.isHidden = true
            return
        }
        let progress = (elapsed - crownStart) / Timing.crownDrop
        crownView.isHidden = progress < 0
        guard !crownView.isHidden else { return }
        let settled = CGFloat(min(progress, 1))
        let pixelScale = max((squareLength / Metrics.crownPixelsPerSquare).rounded(), 1)
        let size = CGSize(width: PlaybackCrownView.sizeInPixels.width * pixelScale, height: PlaybackCrownView.sizeInPixels.height * pixelScale)
        let bounce = UIAccessibility.isReduceMotionEnabled ? 0 : abs(cos(.pi * 1.5 * settled)) * (1 - settled) * Metrics.crownDropHeight * pixelScale
        let square = squareViews[finds[luckiestIndex].squareIndex].frame
        crownView.pixelScale = pixelScale
        crownView.transform = .identity
        crownView.bounds = CGRect(origin: .zero, size: size)
        crownView.center = CGPoint(x: square.maxX - size.width * 0.3, y: square.minY + size.height * 0.1 - bounce)
        crownView.transform = CGAffineTransform(rotationAngle: Metrics.crownTilt)
        crownView.alpha = UIAccessibility.isReduceMotionEnabled ? settled : min(settled * 3, 1)
    }

    fileprivate func updateBanner(latest: Int?) {
        guard let latest = latest, finds[latest].isCelebrated else {
            hideBanner()
            return
        }
        let find = finds[latest]
        let shown = elapsed - findStarts[latest] - Timing.pop
        let staysUp = latest == finds.count - 1 && find.completesBoard
        guard shown >= 0, shown < find.celebrationLength || staysUp else {
            hideBanner()
            return
        }
        bannerView.isHidden = false
        bannerLabel.text = BingoPlaybackView.makeBannerText(for: find)
        let isMajor = find.isMajorCelebration
        let reducesMotion = UIAccessibility.isReduceMotionEnabled
        let scale = reducesMotion ? 1 : BingoPlaybackView.makeBannerScale(at: shown, peak: isMajor ? Metrics.majorBannerPop : Metrics.bannerPop)
        bannerView.transform = CGAffineTransform(scaleX: scale, y: scale)
        bannerView.alpha = reducesMotion ? 1 : CGFloat(min(shown / Timing.bannerRise, 1))
        bannerView.layer.shadowRadius = isMajor ? Metrics.majorBannerGlowRadius : Metrics.bannerGlowRadius
        bannerView.layer.shadowOpacity = BingoPlaybackView.makeGlowOpacity(at: shown, length: isMajor ? Timing.majorGlow : Timing.glow,
                                                                           peak: isMajor ? Metrics.majorBannerGlowOpacity : Metrics.bannerGlowOpacity)
        guard !reducesMotion else {
            sparkleBurstView.time = -1
            return
        }
        if preparedSparklesFor != latest {
            preparedSparklesFor = latest
            let waveCount = find.completesBoard ? 3 : isMajor ? 2 : 1
            let waves = (0..<waveCount).map { BingoSparkleBurstView.Wave(delay: Double($0) * Timing.sparkleWaveGap, count: isMajor ? Metrics.majorSparkles : Metrics.sparkles) }
            sparkleBurstView.prepare(waves: waves, around: bannerView.frame, seed: latest &* 7919 &+ 17)
        }
        sparkleBurstView.time = CGFloat(shown)
    }

    fileprivate func hideBanner() {
        bannerView.isHidden = true
        sparkleBurstView.time = -1
    }

    fileprivate static func makeBannerScale(at time: CFTimeInterval, peak: CGFloat) -> CGFloat {
        guard time >= Timing.bannerRise else {
            let t = CGFloat(time / Timing.bannerRise)
            return Metrics.bannerStartScale + (peak - Metrics.bannerStartScale) * (1 - (1 - t) * (1 - t))
        }
        let t = CGFloat(time - Timing.bannerRise)
        guard t < CGFloat(Timing.bannerSettle) else { return 1 }
        let damping: CGFloat = 7
        let oscillation: CGFloat = 2 * .pi / 0.32
        return 1 + (peak - 1) * exp(-damping * t) * cos(oscillation * t)
    }

    fileprivate static func makeGlowOpacity(at time: CFTimeInterval, length: CFTimeInterval, peak: Float) -> Float {
        let progress = Float(time / length)
        guard progress >= 0, progress < 1 else { return 0 }
        return progress < 0.2 ? peak * progress / 0.2 : peak * (1 - (progress - 0.2) / 0.8)
    }

    fileprivate static func makeBannerText(for find: Find) -> String {
        if find.completesBoard {
            return "Blackout!"
        }
        return find.completedLines.count > 1 ? "\(find.completedLines.count)× Bingo!" : "Bingo!"
    }

    fileprivate static func makePopScale(progress: CGFloat) -> CGFloat {
        let rising: CGFloat = 0.6
        if progress < rising {
            let t = progress / rising
            return Metrics.popOvershoot * (1 - (1 - t) * (1 - t))
        }
        let t = (progress - rising) / (1 - rising)
        return Metrics.popOvershoot + (1 - Metrics.popOvershoot) * t
    }

    fileprivate static func makePulse(progress: CGFloat) -> CGFloat {
        guard progress >= 0, progress < 1 else { return 0 }
        return sin(progress * .pi) * Metrics.celebrationPulse
    }
}
