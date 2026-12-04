import UIKit

final class EvolutionSceneView: UIView {
    fileprivate enum Timing {
        static let shortestIntro: CFTimeInterval = 1.4
        static let pauseAfterAnimation: CFTimeInterval = 0.4
        static let whitening: CFTimeInterval = 0.7
        static let alternating: CFTimeInterval = 4.4
        static let flash: CFTimeInterval = 0.6
        static let typingSpeed: Double = 40
    }

    fileprivate enum Metrics {
        static let slowestSwapsPerSecond: Double = 0.7
        static let fastestSwapsPerSecond: Double = 7
        static let largestSpriteSide: CGFloat = 280
        static let spriteWidthFraction: CGFloat = 0.62
        static let glowSideFactor: CGFloat = 1.8
        static let restingGlow: CGFloat = 0.25
        static let sparkles = 46
        static let sparkleWaveGap: CFTimeInterval = 0.3
        static let textBoxBorder: CGFloat = 3
        static let shortestSilhouetteScale: CGFloat = 0.05
        static let spritePaddingFactor: CGFloat = 1.1
    }

    var onEvolved: (() -> Void)?

    fileprivate let oldSprite: UIImage?
    fileprivate let newSprite: UIImage?
    fileprivate let oldSilhouette: UIImage?
    fileprivate let newSilhouette: UIImage?
    fileprivate let evolvingText: String
    fileprivate let evolvedText: String
    fileprivate let glowView = EvolutionGlowView()
    fileprivate let spriteView = UIImageView()
    fileprivate let animatedView = PokemonSpriteView()
    fileprivate let oldAnimatedView = PokemonSpriteView()
    fileprivate let intro: CFTimeInterval
    fileprivate var hasPlayedOldAnimation = false
    fileprivate let silhouetteView = UIImageView()
    fileprivate let flashView = UIView()
    fileprivate let sparkleView = BingoSparkleBurstView()
    fileprivate let textBox = UIView()
    fileprivate let textLabel = UILabel(style: .body, weight: .semibold, color: Color.textPrimary, lines: 0)
    fileprivate var displayLink: CADisplayLink?
    fileprivate var startTime: CFTimeInterval?
    fileprivate var elapsed: CFTimeInterval = 0
    fileprivate var hasEvolved = false

    fileprivate var alternatingStart: CFTimeInterval {
        return intro + Timing.whitening
    }

    fileprivate var flashStart: CFTimeInterval {
        return alternatingStart + Timing.alternating
    }

    fileprivate var evolvedStart: CFTimeInterval {
        return flashStart + Timing.flash / 2
    }

    var isFinished: Bool {
        return elapsed >= evolvedStart + Double(evolvedText.count) / Timing.typingSpeed
    }

    init(oldName: String, newName: String, oldAssetName: String, newAssetName: String, oldSprite: UIImage?, newSprite: UIImage?) {
        self.oldSprite = oldSprite
        self.newSprite = newSprite
        oldSilhouette = oldSprite?.withTintColor(.white, renderingMode: .alwaysOriginal)
        newSilhouette = newSprite?.withTintColor(.white, renderingMode: .alwaysOriginal)
        intro = max(Timing.shortestIntro, PokemonSpriteView.findAnimationDuration(named: oldAssetName) + Timing.pauseAfterAnimation)
        evolvingText = "What? \(oldName) is evolving!"
        evolvedText = "Congratulations! Your \(oldName) evolved into \(newName)!"
        super.init(frame: .zero)
        backgroundColor = Color.background
        clipsToBounds = true
        for view in [spriteView, silhouetteView] {
            view.contentMode = .scaleAspectFit
            view.layer.magnificationFilter = .nearest
        }
        animatedView.pointsPerPixel = .greatestFiniteMagnitude
        animatedView.allowsTapToPlay = false
        animatedView.isHidden = true
        animatedView.setPokemon(named: newAssetName)
        oldAnimatedView.pointsPerPixel = .greatestFiniteMagnitude
        oldAnimatedView.allowsTapToPlay = false
        oldAnimatedView.setPokemon(named: oldAssetName)
        flashView.backgroundColor = .white
        flashView.isUserInteractionEnabled = false
        textBox.backgroundColor = Color.surface
        textBox.layer.borderColor = Color.accent.cgColor
        textBox.layer.borderWidth = Metrics.textBoxBorder
        textBox.layer.cornerRadius = CornerRadius.standard
        textBox.addAutoLayoutSubviews(textLabel)
        textLabel.pinEdges(to: textBox, insets: UIEdgeInsets(top: Spacing.large, left: Spacing.large, bottom: Spacing.large, right: Spacing.large))
        [glowView, spriteView, oldAnimatedView, animatedView, silhouetteView, sparkleView, flashView].forEach(addSubview)
        addAutoLayoutSubviews(textBox)
        NSLayoutConstraint.activate([
            textBox.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Spacing.screenMargin),
            textBox.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Spacing.screenMargin),
            textBox.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -Spacing.screenMargin)
        ])
        let lines = [evolvingText, evolvedText]
        textLabel.text = lines.max { $0.count < $1.count }
        isAccessibilityElement = true
        accessibilityLabel = evolvedText
        update()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let textTop = textBox.frame.minY > 0 ? textBox.frame.minY : bounds.maxY
        let side = min(bounds.width * Metrics.spriteWidthFraction, Metrics.largestSpriteSide, textTop - safeAreaInsets.top - Spacing.extraLarge * 2)
        let center = CGPoint(x: bounds.midX, y: safeAreaInsets.top + (textTop - safeAreaInsets.top) / 2)
        for view in [spriteView, oldAnimatedView, animatedView, silhouetteView] {
            view.transform = .identity
            view.bounds = CGRect(x: 0, y: 0, width: side * Metrics.spritePaddingFactor, height: side * Metrics.spritePaddingFactor)
            view.center = center
        }
        let glowSide = side * Metrics.glowSideFactor
        glowView.frame = CGRect(x: center.x - glowSide / 2, y: center.y - glowSide / 2, width: glowSide, height: glowSide)
        flashView.frame = bounds
        sparkleView.frame = bounds
        sparkleView.prepare(waves: (0..<3).map { BingoSparkleBurstView.Wave(delay: Double($0) * Metrics.sparkleWaveGap, count: Metrics.sparkles) },
                            around: CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side), seed: 302)
        update()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            stopDisplayLink()
        }
    }

    func play() {
        guard displayLink == nil else { return }
        if !hasPlayedOldAnimation {
            hasPlayedOldAnimation = true
            oldAnimatedView.playAnimationOnce()
        }
        startTime = nil
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func skipToEnd() {
        elapsed = max(elapsed, evolvedStart + Double(evolvedText.count) / Timing.typingSpeed + Timing.flash)
        startTime = nil
        update()
    }

    func render(at time: CFTimeInterval) {
        elapsed = time
        startTime = nil
        update()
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

    // MARK: Drawing

    fileprivate func update() {
        updateSprites()
        updateGlow()
        updateFlash()
        updateText()
        let sparkleTime = elapsed - evolvedStart
        sparkleView.time = UIAccessibility.isReduceMotionEnabled ? -1 : CGFloat(sparkleTime)
        if elapsed >= evolvedStart, !hasEvolved {
            hasEvolved = true
            animatedView.playAnimationOnce()
            onEvolved?()
        }
        if isFinished, elapsed > evolvedStart + Timing.flash + Double(sparkleView.duration) {
            stopDisplayLink()
        }
    }

    fileprivate func updateSprites() {
        spriteView.transform = .identity
        silhouetteView.transform = .identity
        animatedView.isHidden = elapsed < evolvedStart
        oldAnimatedView.isHidden = elapsed >= alternatingStart
        if elapsed >= evolvedStart {
            spriteView.image = newSprite
            spriteView.alpha = 0
            silhouetteView.image = newSilhouette
            silhouetteView.alpha = CGFloat(max(1 - (elapsed - evolvedStart) / (Timing.flash / 2), 0))
            return
        }
        guard elapsed >= alternatingStart else {
            spriteView.image = oldSprite
            spriteView.alpha = 0
            silhouetteView.image = oldSilhouette
            silhouetteView.alpha = CGFloat(min(max((elapsed - intro) / Timing.whitening, 0), 1))
            return
        }
        spriteView.alpha = 0
        silhouetteView.alpha = 1
        let swing = cos(2 * .pi * findSwapPhase(at: elapsed - alternatingStart))
        silhouetteView.image = swing >= 0 ? oldSilhouette : newSilhouette
        let scale = max(CGFloat(abs(swing)), Metrics.shortestSilhouetteScale)
        silhouetteView.transform = CGAffineTransform(scaleX: scale, y: scale)
    }

    fileprivate func findSwapPhase(at time: CFTimeInterval) -> Double {
        let span = Timing.alternating
        let t = min(max(time, 0), span)
        let acceleration = (Metrics.fastestSwapsPerSecond - Metrics.slowestSwapsPerSecond) / span
        return (Metrics.slowestSwapsPerSecond * t + acceleration * t * t / 2) / 2
    }

    fileprivate func updateGlow() {
        let progress = CGFloat(min(max((elapsed - intro) / (flashStart - intro), 0), 1))
        let afterEvolving = elapsed >= evolvedStart
        glowView.intensity = afterEvolving ? Metrics.restingGlow : Metrics.restingGlow + (1 - Metrics.restingGlow) * progress
        glowView.alpha = elapsed >= intro || afterEvolving ? 1 : 0
    }

    fileprivate func updateFlash() {
        let progress = (elapsed - flashStart) / Timing.flash
        guard progress >= 0, progress < 1 else {
            flashView.alpha = 0
            return
        }
        flashView.alpha = CGFloat(UIAccessibility.isReduceMotionEnabled ? 0 : sin(progress * .pi))
    }

    fileprivate func updateText() {
        let isEvolved = elapsed >= evolvedStart
        let text = isEvolved ? evolvedText : evolvingText
        let typingStart = isEvolved ? evolvedStart : 0
        let shown = min(max(Int((elapsed - typingStart) * Timing.typingSpeed), 0), text.count)
        let attributed = NSMutableAttributedString(string: text, attributes: [.foregroundColor: Color.textPrimary])
        attributed.addAttribute(.foregroundColor, value: UIColor.clear, range: NSRange(location: shown, length: text.count - shown))
        textLabel.attributedText = attributed
    }
}

final class EvolutionGlowView: UIView {
    var intensity: CGFloat = 0 {
        didSet {
            setNeedsDisplay()
        }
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
        guard let context = UIGraphicsGetCurrentContext(),
              let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: [Color.Orange200.withAlphaComponent(intensity).cgColor, Color.accent.withAlphaComponent(intensity * 0.4).cgColor,
                                                 Color.accent.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 0.45, 1]) else { return }
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: bounds.width / 2, options: [])
    }
}
