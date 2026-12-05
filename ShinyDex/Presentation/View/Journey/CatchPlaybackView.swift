import UIKit

enum CatchPlaybackStyle: String, CaseIterable {
    case run
    case rain
    case fishing
    case headbutt
    case rockSmash
    case surfing
    case gift

    var title: String {
        switch self {
        case .run: return "Route Run"
        case .rain: return "Pokémon Rain"
        case .fishing: return "Fishing"
        case .headbutt: return "Headbutt"
        case .rockSmash: return "Rock Smash"
        case .surfing: return "Surfing"
        case .gift: return "Gift"
        }
    }

    var hasPhaseBursts: Bool {
        return [.fishing, .headbutt, .rockSmash, .surfing].contains(self)
    }

    fileprivate var scrolls: Bool {
        return [.run, .rockSmash, .surfing].contains(self)
    }

    fileprivate var hasSplashes: Bool {
        return self == .fishing || self == .surfing
    }
}

final class CatchPlaybackView: UIView, RecordablePlayback {
    struct Find {
        let sheet: OverworldSheet
        let ball: UIImage?
        let foundAt: Int
        var gotAway = false
        var burst: [OverworldSheet] = []
    }

    enum EvolutionMoment {
        case useItem(UIImage?)
        case battle(heldItem: UIImage?)
        case friendship
        case trade(heldItem: UIImage?)
    }

    struct Stage {
        let sheet: OverworldSheet
        let name: String
        var moment: EvolutionMoment? = nil
        var momentCaption: String? = nil
    }

    struct Badge {
        let text: String
        let isHighlighted: Bool
    }

    fileprivate enum Timing {
        static let intro: CFTimeInterval = 0.6
        static let encounterInterval: CFTimeInterval = 0.75
        static let firstRainInterval: CFTimeInterval = 0.55
        static let shortestRainInterval: CFTimeInterval = 0.16
        static let rainSpeedUp: Double = 0.85
        static let fall: CFTimeInterval = 0.55
        static let bounceAway: CFTimeInterval = 0.8
        static let shinyFall: CFTimeInterval = 0.8
        static let shinyBounce: CFTimeInterval = 0.45
        static let rainPause: CFTimeInterval = 0.6
        static let bonk: CFTimeInterval = 0.14
        static let shortestRun: CFTimeInterval = 1.2
        static let revealDelay: CFTimeInterval = 0.25
        static let giftHold: CFTimeInterval = 1
        static let pop: CFTimeInterval = 0.3
        static let stopping: CFTimeInterval = 0.5
        static let windUp: CFTimeInterval = 0.45
        static let throwGesture: CFTimeInterval = 0.35
        static let ballFlight: CFTimeInterval = 0.7
        static let absorb: CFTimeInterval = 0.25
        static let drop: CFTimeInterval = 0.35
        static let shakePause: CFTimeInterval = 0.5
        static let shake: CFTimeInterval = 0.45
        static let zoomIn: CFTimeInterval = 0.18
        static let zoomOut: CFTimeInterval = 0.35
        static let click: CFTimeInterval = 0.7
        static let release: CFTimeInterval = 0.3
        static let joinWalk: CFTimeInterval = 0.5
        static let flee: CFTimeInterval = 1.1
        static let turnPause: CFTimeInterval = 0.25
        static let hop: CFTimeInterval = 0.35
        static let ballRaiseStep: CFTimeInterval = 0.18
        static let endCardDelay: CFTimeInterval = 0.3
        static let fade: CFTimeInterval = 0.4
        static let sparkle: CFTimeInterval = 0.6
        static let shinyBurst: CFTimeInterval = 1.1
        static let counterPop: CFTimeInterval = 0.4
        static let phaseThrowDelay: CFTimeInterval = 0.2
        static let phaseShakeDelay: CFTimeInterval = 0.25
        static let phaseShake: CFTimeInterval = 0.4
        static let phaseFlee: CFTimeInterval = 0.8
        static let playerStepsPerSecond: Double = 10
        static let companionStepsPerSecond: Double = 6
        static let idleStepsPerSecond: Double = 2.5
        static let recordedEndHold: CFTimeInterval = 2.5
        static let evolutionDelay: CFTimeInterval = 0.35
        static let evolvingNotice: CFTimeInterval = 0.7
        static let whitening: CFTimeInterval = 0.3
        static let morph: CFTimeInterval = 2.2
        static let evolvedHold: CFTimeInterval = 1.2
        static let evolutionMoment: CFTimeInterval = 2
        static let slowestFlicker: Double = 2
        static let fastestFlicker: Double = 14
        static let fishingInterval: CFTimeInterval = 1.3
        static let giftInterval: CFTimeInterval = 1
        static let giftToss: CFTimeInterval = 0.35
        static let giftedStand: CFTimeInterval = 0.25
        static let giftedWalkOff: CFTimeInterval = 0.7
        static let castLead: CFTimeInterval = 0.7
        static let castWindUp: CFTimeInterval = 0.1
        static let castSwing: CFTimeInterval = 0.2
        static let castFlight: CFTimeInterval = 0.25
        static let bite: CFTimeInterval = 0.2
        static let floatBobsPerSecond: Double = 3
        static let leap: CFTimeInterval = 0.45
        static let lineSnap: CFTimeInterval = 0.12
        static let reel: CFTimeInterval = 0.5
        static let splash: CFTimeInterval = 0.4
        static let phaseCatch: CFTimeInterval = phaseThrowDelay + ballFlight + absorb + phaseShakeDelay * 2 + phaseShake
        static let headbuttInterval: CFTimeInterval = 1.25
        static let headbuttLead: CFTimeInterval = 0.3
        static let treeShake: CFTimeInterval = 0.45
        static let treeShakesPerSecond: Double = 7
        static let dropDelay: CFTimeInterval = 0.12
        static let canopyFall: CFTimeInterval = 0.4
        static let fallenStand: CFTimeInterval = 0.25
        static let runOff: CFTimeInterval = 0.8
        static let smashInterval: CFTimeInterval = 1.5
        static let smashLead: CFTimeInterval = 0.3
        static let smashPose: CFTimeInterval = 0.4
        static let rockBreakStep: CFTimeInterval = 0.1
        static let rockPopDelay: CFTimeInterval = 0.2
        static let smashedStand: CFTimeInterval = 0.3
        static let surfInterval: CFTimeInterval = 0.85
        static let surfaced: CFTimeInterval = 0.75
        static let surfBobsPerSecond: Double = 2
    }

    fileprivate enum FieldMove {
        static let emptyRockEvery = 3
    }

    fileprivate enum Metrics {
        static let pixelScales: [CGFloat] = [3, 2.5, 2, 1.5]
        static let visibleWorldWidth: CGFloat = 150
        static let playerPosition: CGFloat = 0.28
        static let giftPlayerPosition: CGFloat = 0.4
        static let rainPlayerPosition: CGFloat = 0.4
        static let encounterPosition: CGFloat = 0.7
        static let runSpeed: CGFloat = 64
        static let shinyGap: CGFloat = 58
        static let besidePlayer: CGFloat = 24
        static let followerSpacing: CGFloat = 20
        static let largeFollowerSpacing: CGFloat = 36
        static let followerHalfWidth: CGFloat = 12
        static let largeFollowerHalfWidth: CGFloat = 24
        static let followerRowGap: CGFloat = 12
        static let maximumFollowerRows = 3
        static let tightestSpacingFactor: CGFloat = 0.5
        static let grassRise: CGFloat = 13
        static let foregroundDrop: CGFloat = 4
        static let pathAbovePlayer: CGFloat = 16
        static let pathBelowPlayer: CGFloat = 6
        static let ballSize: CGFloat = 10
        static let ballArc: CGFloat = 30
        static let ballSpins: CGFloat = 1.5
        static let dropBounce: CGFloat = 5
        static let shakeAngle: CGFloat = 0.5
        static let zoomPerShake: CGFloat = 0.07
        static let hopHeight: CGFloat = 6
        static let momentItemSide: CGFloat = 14
        static let itemArc: CGFloat = 12
        static let opponentGap: CGFloat = 40
        static let chargeDistance: CGFloat = 26
        static let faintDrop: CGFloat = 10
        static let joinArc: CGFloat = 10
        static let fleeDistance: CGFloat = 220
        static let maximumEncounters = 12
        static let latestPhaseShare = 0.92
        static let maximumRain = 30
        static let encountersPerDoubling: Double = 1.2
        static let rainPerDoubling: Double = 2.5
        static let headHeight: CGFloat = 0.8
        static let headJitter: CGFloat = 4
        static let bounceDistance: CGFloat = 70
        static let bounceRise: CGFloat = 120
        static let bounceFall: CGFloat = 260
        static let shinyBounceArc: CGFloat = 22
        static let bonkSquash: CGFloat = 0.85
        static let counterPopScale: CGFloat = 0.3
        static let poppedStartScale: CGFloat = 0.2
        static let sceneryTileWidth: CGFloat = 32
        static let maximumCasts = 8
        static let maximumGifts = 8
        static let giftsPerDoubling: Double = 0.9
        static let castsPerDoubling: Double = 0.9
        static let floatPosition: CGFloat = 0.72
        static let floatDepth: CGFloat = 26
        static let rodHand = CGPoint(x: 21, y: 21)
        static let rodReach = CGPoint(x: 8, y: -11)
        static let castArc: CGFloat = 16
        static let floatBob: CGFloat = 1
        static let leapHeight: CGFloat = 14
        static let leapDrift: CGFloat = 6
        static let windUpFrame = 0
        static let swingFrame = 1
        static let rodRaisedFrame = 2
        static let lineOutFrame = 3
        static let burstGravity: CGFloat = 900
        static let burstLowestApex: CGFloat = 16
        static let burstApexStep: CGFloat = 7
        static let burstSlowestDrift: CGFloat = -150
        static let burstDriftRange: CGFloat = 330
        static let burstDriftJitter: CGFloat = 10
        static let burstLandingDepths: [CGFloat] = [-30, 6, -14, -4, -24, 2]
        static let groundBurstLandingDepths: [CGFloat] = [-8, 4, -4, 6, -10, 2]
        static let treeReach: CGFloat = 30
        static let treeRootDepth: CGFloat = 2
        static let canopyDrop = CGPoint(x: 12, y: -36)
        static let canopyBurstSpread: CGFloat = 24
        static let lungeDistance: CGFloat = 5
        static let treeShakeDistance: CGFloat = 1
        static let runOffSpeed: CGFloat = 150
        static let rockReach: CGFloat = 30
        static let rockSpacing: CGFloat = 46
        static let surfSpeed: CGFloat = 44
        static let surfBob: CGFloat = 1
        static let surfacingLanes: [CGFloat] = [-9, 3, -5, 5]
        static let shinySurfacingLane: CGFloat = -2
        static let maximumHeadbutts = 8
        static let maximumSmashes = 7
        static let maximumSurfacings = 12
        static let fieldMovesPerDoubling: Double = 0.9
        static let surfacingsPerDoubling: Double = 1.2
    }

    fileprivate struct BurstLeap {
        let driftPerSecond: CGFloat
        let apex: CGFloat
        let landingDepth: CGFloat

        var launchSpeed: CGFloat {
            return sqrt(2 * Metrics.burstGravity * apex)
        }

        var airtime: CFTimeInterval {
            return CFTimeInterval(2 * launchSpeed / Metrics.burstGravity)
        }

        func findHeight(after seconds: CFTimeInterval) -> CGFloat {
            let t = CGFloat(seconds)
            return launchSpeed * t - Metrics.burstGravity * t * t / 2
        }
    }

    fileprivate struct RockSmash {
        let time: CFTimeInterval
        let busy: CFTimeInterval
        let rock: Int
    }

    fileprivate struct FishingCast {
        let hook: CFTimeInterval
        let isReeledIn: Bool
        let target: OverworldSpriteView
    }

    fileprivate struct Layout {
        var pixelScale: CGFloat = 1
        var playerFeet = CGPoint.zero
        var followerFeet = [Int: CGPoint]()
        var rowCount = 1
    }

    var onFinished: (() -> Void)?

    static let ballSideInPixels = Int(Metrics.ballSize)

    static func makeBallImage(named name: String) -> UIImage? {
        return PixelArt.makePixelatedImage(named: name, sideInPixels: Int(Metrics.ballSize))
    }

    fileprivate let style: CatchPlaybackStyle
    fileprivate let stage = UIView()
    fileprivate let player: OverworldSpriteView
    fileprivate let fishingPlayer: OverworldSpriteView?
    fileprivate let shiny: OverworldSpriteView
    fileprivate let shinyBall = UIImageView()
    fileprivate let shinySparkle = PlaybackSparkleView()
    fileprivate let shinyBurst = PlaybackShinyBurstView()
    fileprivate let heldBall = UIImageView()
    fileprivate let momentItem = UIImageView()
    fileprivate let momentSparkle = PlaybackSparkleView()
    fileprivate let pokemonHearts = PlaybackHeartsView()
    fileprivate let playerHearts = PlaybackHeartsView()
    fileprivate let opponent: OverworldSpriteView?
    fileprivate let stages: [Stage]
    fileprivate let stageViews: [OverworldSpriteView]
    fileprivate let silhouetteViews: [OverworldSpriteView]
    fileprivate let regularViews: [OverworldSpriteView]
    fileprivate let regularTimes: [CFTimeInterval]
    fileprivate let phases: [Find]
    fileprivate let phaseViews: [OverworldSpriteView]
    fileprivate let phaseBalls: [UIImageView]
    fileprivate let phaseSparkles: [PlaybackSparkleView]
    fileprivate let phaseBurstViews: [[OverworldSpriteView]]
    fileprivate let encounters: Int
    fileprivate let gotAway: Bool
    fileprivate let shinyName: String
    fileprivate let ground = PlaybackGroundView()
    fileprivate let tackle = PlaybackFishingTackleView()
    fileprivate let weatherView = PlaybackWeatherView()
    fileprivate let weatherOverride: OverworldSprites.Weather?
    fileprivate let giftArt: OverworldSprites.SceneryArt?
    fileprivate let roomClip = UIView()
    fileprivate let roomView = UIImageView()
    fileprivate let giftPropView = UIImageView()
    fileprivate let treeView = UIImageView()
    fileprivate let rockViews: [OverworldSpriteView]
    fileprivate let titleLabel = UILabel(style: .title2, weight: .bold, color: Color.textPrimary)
    fileprivate let subtitleLabel = UILabel(style: .subheadline, weight: .semibold, color: Color.accent)
    fileprivate let captionLabel = UILabel(style: .footnote, weight: .semibold, color: Color.textSecondary)
    fileprivate let recapLabel = UILabel(style: .footnote, weight: .semibold, color: Color.textSecondary, lines: 3)
    fileprivate let counterCaptionLabel = UILabel(style: .caption1, weight: .semibold, color: Color.textTertiary)
    fileprivate let counterLabel = UILabel(style: .title1, weight: .bold, color: Color.textPrimary)
    fileprivate let footerLabel = UILabel(style: .caption2, weight: .semibold, color: Color.textQuaternary)
    fileprivate let badgeLabel: PlaybackBadgeLabel?
    fileprivate var layout = Layout()
    fileprivate var displayLink: CADisplayLink?
    fileprivate var startTime: CFTimeInterval?
    fileprivate var elapsed: CFTimeInterval = 0
    fileprivate var hasFinished = false
    fileprivate var isRecording = false
    fileprivate lazy var regularsCrowdedByPhases = findRegularsCrowdedByPhases()
    fileprivate lazy var phaseTimes = findPhaseTimes()
    fileprivate lazy var rockSmashes = findRockSmashes()

    var recordingDuration: CFTimeInterval {
        return duration + Timing.recordedEndHold
    }

    // MARK: Timeline

    fileprivate var encounterSpan: CFTimeInterval {
        switch style {
        case .run:
            return max(Double(max(regularViews.count, phases.count)) * Timing.encounterInterval, Timing.shortestRun)
        case .rain:
            let lastDrop = (regularTimes.last ?? Timing.intro) - Timing.intro
            return max(lastDrop + Timing.fall, Timing.shortestRun)
        case .fishing, .headbutt, .rockSmash:
            return max(Double(regularViews.count) * attemptInterval, Double(phases.count) * phaseCatchSpacing, Timing.shortestRun)
        case .surfing:
            return max(Double(max(regularViews.count, phases.count)) * Timing.surfInterval, Timing.shortestRun)
        case .gift:
            return Double(regularViews.count) * Timing.giftInterval
        }
    }

    fileprivate var attemptInterval: CFTimeInterval {
        switch style {
        case .headbutt: return Timing.headbuttInterval
        case .rockSmash: return Timing.smashInterval
        default: return Timing.fishingInterval
        }
    }

    fileprivate var attemptLead: CFTimeInterval {
        switch style {
        case .fishing: return Timing.castLead
        case .headbutt: return Timing.headbuttLead
        case .rockSmash: return Timing.smashLead
        default: return 0
        }
    }

    fileprivate var phaseArrivalDelay: CFTimeInterval {
        switch style {
        case .fishing: return Timing.reel
        case .headbutt: return Timing.dropDelay + Timing.canopyFall
        case .rockSmash: return Timing.rockPopDelay
        default: return 0
        }
    }

    fileprivate var phaseLanding: CFTimeInterval {
        return phaseArrivalDelay + Timing.phaseCatch
    }

    fileprivate var phaseCatchSpacing: CFTimeInterval {
        let walkToNextRock = style == .rockSmash ? CFTimeInterval(Metrics.rockSpacing / Metrics.runSpeed) + Timing.phaseFlee : 0
        return attemptLead + phaseLanding + walkToNextRock
    }

    fileprivate var shinyDropTime: CFTimeInterval {
        return Timing.intro + encounterSpan + Timing.rainPause
    }

    fileprivate var shinyHitTime: CFTimeInterval {
        return shinyDropTime + Timing.shinyFall
    }

    fileprivate var revealTime: CFTimeInterval {
        switch style {
        case .run: return Timing.intro + encounterSpan + Timing.revealDelay
        case .rain: return shinyHitTime + Timing.shinyBounce
        case .fishing, .headbutt, .rockSmash: return Timing.intro + encounterSpan + attemptLead + Timing.revealDelay
        case .surfing: return Timing.intro + encounterSpan + Timing.revealDelay
        case .gift: return Timing.intro + encounterSpan + Timing.giftHold
        }
    }

    fileprivate var stopEnd: CFTimeInterval {
        return revealTime + Timing.stopping
    }

    fileprivate var burstTime: CFTimeInterval {
        switch style {
        case .run, .surfing: return revealTime + Timing.pop
        case .rain, .fishing: return revealTime
        case .headbutt: return revealTime + Timing.dropDelay + Timing.canopyFall
        case .rockSmash: return revealTime + Timing.rockPopDelay + Timing.pop
        case .gift: return releaseTime
        }
    }

    fileprivate var throwTime: CFTimeInterval {
        guard style != .gift else { return stopEnd + Timing.windUp }
        return max(stopEnd + Timing.windUp, burstTime + Timing.shinyBurst)
    }

    fileprivate var landTime: CFTimeInterval {
        return throwTime + Timing.ballFlight
    }

    fileprivate var restTime: CFTimeInterval {
        return landTime + Timing.absorb + Timing.drop
    }

    fileprivate var shakeCount: Int {
        guard style != .gift else { return 0 }
        return gotAway ? 2 : 3
    }

    fileprivate var shakesEnd: CFTimeInterval {
        return findShakeStart(shakeCount - 1) + Timing.shake
    }

    fileprivate var clickTime: CFTimeInterval {
        return shakesEnd + Timing.shakePause
    }

    fileprivate var releaseTime: CFTimeInterval {
        return gotAway ? shakesEnd + Timing.shakePause / 2 : clickTime + Timing.click
    }

    fileprivate var joinStart: CFTimeInterval {
        return releaseTime + Timing.release
    }

    fileprivate var evolutionStart: CFTimeInterval {
        return joinStart + Timing.joinWalk + Timing.evolutionDelay
    }

    fileprivate var evolutionStepLength: CFTimeInterval {
        return Timing.evolvingNotice + Timing.whitening + Timing.morph + Timing.evolvedHold
    }

    fileprivate var evolutionSteps: Int {
        return gotAway ? 0 : stages.count - 1
    }

    fileprivate var turnTime: CFTimeInterval {
        guard !gotAway else { return joinStart + Timing.turnPause }
        guard evolutionSteps > 0 else { return joinStart + Timing.joinWalk + Timing.turnPause }
        return findEvolutionStepStart(evolutionSteps) + Timing.turnPause
    }

    fileprivate var endCardStart: CFTimeInterval {
        return max(turnTime + Timing.hop + Timing.endCardDelay, gotAway ? joinStart + Timing.flee : 0)
    }

    fileprivate var duration: CFTimeInterval {
        return endCardStart + Timing.fade
    }

    init(style: CatchPlaybackStyle, title: String, subtitle: String, recap: String?, badge: Badge?, player: OverworldSheet, stages: [Stage], shinyBall ball: UIImage?, heldBallName: String?,
         regulars: [OverworldSheet], encounters: Int, gotAway: Bool, phases: [Find], sceneries: [OverworldSprites.SceneryArt], weather: OverworldSprites.Weather?,
         opponent: OverworldSheet? = nil, fishingPlayer: OverworldSheet? = nil, headbuttTree: UIImage? = nil, rock: OverworldSheet? = nil) {
        self.opponent = opponent.map { OverworldSpriteView(sheet: $0) }
        self.fishingPlayer = fishingPlayer.map { OverworldSpriteView(sheet: $0) }
        self.style = style
        self.player = OverworldSpriteView(sheet: player)
        self.stages = stages
        shiny = OverworldSpriteView(sheet: stages[0].sheet)
        stageViews = stages.map { OverworldSpriteView(sheet: $0.sheet) }
        silhouetteViews = stages.map { OverworldSpriteView(sheet: $0.sheet.makeSilhouette()) }
        self.encounters = encounters
        self.gotAway = gotAway && style != .gift
        let phases = style == .gift ? [] : phases
        self.phases = phases
        shinyName = stages[0].name
        let times = CatchPlaybackView.makeEncounterTimes(style: style, encounters: encounters)
        regularTimes = regulars.isEmpty ? [] : times
        regularViews = regulars.isEmpty ? [] : times.indices.map { OverworldSpriteView(sheet: regulars[$0 % regulars.count]) }
        phaseViews = phases.map { OverworldSpriteView(sheet: $0.sheet) }
        phaseBalls = phases.map { find in
            let view = UIImageView(image: find.ball)
            view.layer.magnificationFilter = .nearest
            view.contentMode = .scaleAspectFit
            view.layer.anchorPoint = CGPoint(x: 0.5, y: 1)
            return view
        }
        phaseSparkles = phases.map { _ in PlaybackSparkleView() }
        phaseBurstViews = phases.map { style.hasPhaseBursts ? $0.burst.map { OverworldSpriteView(sheet: $0) } : [] }
        let rockCount = style == .rockSmash ? regularViews.count + phases.count + 1 : 0
        rockViews = rock.map { sheet in (0..<rockCount).map { _ in OverworldSpriteView(sheet: sheet) } } ?? []
        treeView.image = style == .headbutt ? headbuttTree : nil
        weatherOverride = weather
        badgeLabel = badge.map { PlaybackBadgeLabel(text: $0.text, isHighlighted: $0.isHighlighted) }
        ground.sceneries = sceneries
        giftArt = style == .gift ? sceneries.first : nil
        super.init(frame: .zero)
        backgroundColor = Color.background
        clipsToBounds = true
        shinyBall.image = ball
        shinyBall.layer.magnificationFilter = .nearest
        shinyBall.contentMode = .scaleAspectFit
        shinyBall.layer.anchorPoint = CGPoint(x: 0.5, y: 1)
        heldBall.image = heldBallName.flatMap { PixelArt.makePixelatedImage(named: $0, sideInPixels: player.heldBallSide) }
        heldBall.layer.magnificationFilter = .nearest
        heldBall.isHidden = true
        titleLabel.text = title
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        subtitleLabel.text = subtitle
        subtitleLabel.textAlignment = .center
        captionLabel.textAlignment = .center
        recapLabel.text = recap
        recapLabel.textAlignment = .center
        counterCaptionLabel.text = "ENCOUNTERS"
        counterCaptionLabel.textAlignment = .center
        counterLabel.font = UIFont.make(.title1, weight: .bold, monospacedDigits: true)
        counterLabel.textAlignment = .center
        footerLabel.text = "ShinyDex"
        addSubview(stage)
        stage.addSubview(ground)
        setUpGiftScenery()
        tackle.isHidden = !style.hasSplashes
        stage.addSubview(tackle)
        treeView.layer.magnificationFilter = .nearest
        treeView.isHidden = treeView.image == nil
        stage.addSubview(treeView)
        rockViews.forEach(stage.addSubview)
        regularViews.forEach(stage.addSubview)
        phaseViews.forEach(stage.addSubview)
        phaseBurstViews.joined().forEach(stage.addSubview)
        ([self.player, shiny, shinyBall, heldBall] + [self.fishingPlayer].compactMap { $0 }).forEach(stage.addSubview)
        (stageViews + silhouetteViews).forEach(stage.addSubview)
        stage.addSubview(shinySparkle)
        stage.addSubview(shinyBurst)
        momentItem.contentMode = .scaleAspectFit
        momentItem.layer.magnificationFilter = .nearest
        momentItem.isHidden = true
        self.opponent?.isHidden = true
        ([momentItem, momentSparkle, pokemonHearts, playerHearts] + [self.opponent].compactMap { $0 }).forEach(stage.addSubview)
        phaseBalls.forEach(stage.addSubview)
        phaseSparkles.forEach(stage.addSubview)
        weatherView.layer.zPosition = 10_000
        stage.addSubview(weatherView)
        addAutoLayoutSubviews(titleLabel, subtitleLabel, footerLabel)
        ([captionLabel, recapLabel, counterCaptionLabel, counterLabel] + [badgeLabel].compactMap { $0 }).forEach(addSubview)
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
        accessibilityLabel = "Catch playback"
        accessibilityValue = [title, subtitle, "\(encounters.grouped) encounters", gotAway ? "Got away" : "Caught", recap, badge?.text].compactMap { $0 }.joined(separator: ", ")
        update()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    fileprivate static func makeEncounterTimes(style: CatchPlaybackStyle, encounters: Int) -> [CFTimeInterval] {
        guard encounters > 1 else { return [] }
        let doublings = log2(Double(encounters))
        switch style {
        case .run:
            let count = min(Metrics.maximumEncounters, max(1, Int(doublings * Metrics.encountersPerDoubling)))
            return (0..<count).map { Timing.intro + Double($0) * Timing.encounterInterval }
        case .rain:
            let count = min(Metrics.maximumRain, max(1, Int(doublings * Metrics.rainPerDoubling)))
            var time = Timing.intro
            return (0..<count).map { index in
                defer { time += max(Timing.firstRainInterval * pow(Timing.rainSpeedUp, Double(index)), Timing.shortestRainInterval) }
                return time
            }
        case .fishing:
            let count = min(Metrics.maximumCasts, max(1, Int(doublings * Metrics.castsPerDoubling)))
            return (0..<count).map { Timing.intro + Timing.castLead + Double($0) * Timing.fishingInterval }
        case .gift:
            let count = min(Metrics.maximumGifts, max(1, Int(doublings * Metrics.giftsPerDoubling)))
            return (0..<count).map { Timing.intro + Double($0) * Timing.giftInterval }
        case .headbutt:
            let count = min(Metrics.maximumHeadbutts, max(1, Int(doublings * Metrics.fieldMovesPerDoubling)))
            return (0..<count).map { Timing.intro + Timing.headbuttLead + Double($0) * Timing.headbuttInterval }
        case .rockSmash:
            let count = min(Metrics.maximumSmashes, max(1, Int(doublings * Metrics.fieldMovesPerDoubling)))
            return (0..<count).map { Timing.intro + Timing.smashLead + Double($0) * Timing.smashInterval + Timing.smashInterval / 2 }
        case .surfing:
            let count = min(Metrics.maximumSurfacings, max(1, Int(doublings * Metrics.surfacingsPerDoubling)))
            return (0..<count).map { Timing.intro + Double($0) * Timing.surfInterval }
        }
    }

    fileprivate func setUpGiftScenery() {
        guard let giftArt = giftArt else { return }
        ground.isHidden = giftArt.room != nil
        weatherView.isHidden = giftArt.room != nil
        roomClip.clipsToBounds = true
        roomClip.layer.zPosition = -1
        roomView.image = giftArt.room
        roomView.layer.magnificationFilter = .nearest
        roomClip.addSubview(roomView)
        stage.addSubview(roomClip)
        giftPropView.image = giftArt.giftProp
        giftPropView.layer.magnificationFilter = .nearest
        stage.addSubview(giftPropView)
    }

    fileprivate func layoutGiftScenery() {
        guard let giftArt = giftArt else { return }
        let scale = layout.pixelScale
        roomClip.frame = CGRect(x: 0, y: ground.artTop, width: bounds.width, height: max(ground.artBottom - ground.artTop, 0))
        if let room = giftArt.room {
            roomView.frame = CGRect(x: layout.playerFeet.x - giftArt.roomPlayerFeet.x * scale, y: layout.playerFeet.y - giftArt.roomPlayerFeet.y * scale - ground.artTop,
                                    width: room.size.width * scale, height: room.size.height * scale)
        }
        if let prop = giftArt.giftProp {
            let feet = CGPoint(x: layout.playerFeet.x + (giftArt.giftSpot?.x ?? 0) * scale, y: layout.playerFeet.y)
            giftPropView.frame = CGRect(x: feet.x - giftArt.giftPropFeet.x * scale, y: feet.y - giftArt.giftPropFeet.y * scale,
                                        width: prop.size.width * scale, height: prop.size.height * scale)
            giftPropView.layer.zPosition = feet.y
        }
    }

    fileprivate func findPlayerX(at position: CGFloat, scale: CGFloat) -> CGFloat {
        guard let giftArt = giftArt, let room = giftArt.room else { return (bounds.width * position).rounded() }
        return ((bounds.width - room.size.width * scale) / 2 + giftArt.roomPlayerFeet.x * scale).rounded()
    }

    fileprivate func findArtHeightAbovePath() -> CGFloat {
        guard let giftArt = giftArt, giftArt.room != nil else { return ground.findArtHeightAbovePath() }
        return (giftArt.roomPlayerFeet.y - Metrics.pathAbovePlayer) * layout.pixelScale
    }

    fileprivate var giftedFeet: CGPoint {
        return CGPoint(x: layout.playerFeet.x + Metrics.shinyGap * layout.pixelScale, y: layout.playerFeet.y)
    }

    fileprivate func findTossedGift(at time: CFTimeInterval) -> Int? {
        return regularTimes.indices.last { regularTimes[$0] <= time && time < regularTimes[$0] + Timing.giftToss }
    }

    fileprivate var giftBallFeet: CGPoint? {
        guard let spot = giftArt?.giftSpot else { return nil }
        return CGPoint(x: layout.playerFeet.x + spot.x * layout.pixelScale, y: layout.playerFeet.y + spot.y * layout.pixelScale)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let screenScale = UIScreen.main.scale
        let fitting = Metrics.pixelScales.first { bounds.width / $0 >= Metrics.visibleWorldWidth } ?? Metrics.pixelScales.last ?? 1
        let scale = (fitting * screenScale).rounded() / screenScale
        let position: CGFloat
        switch style {
        case .rain: position = Metrics.rainPlayerPosition
        case .gift: position = Metrics.giftPlayerPosition
        case .run, .fishing, .headbutt, .rockSmash, .surfing: position = Metrics.playerPosition
        }
        stage.transform = .identity
        stage.frame = bounds
        ground.frame = bounds
        tackle.frame = bounds
        tackle.pixelScale = scale
        weatherView.frame = bounds
        weatherView.pixelScale = scale
        ground.pixelScale = scale
        layout = Layout(pixelScale: scale, playerFeet: CGPoint(x: findPlayerX(at: position, scale: scale), y: bounds.midY.rounded()))
        arrangeFollowers()
        layoutPathAndText()
        let missingArtRoom = subtitleLabel.frame.maxY + Spacing.extraSmall + findArtHeightAbovePath() - ground.pathTop
        let spareTextRoom = footerLabel.frame.minY - Spacing.large - counterLabel.frame.maxY
        let drop = min(missingArtRoom, spareTextRoom).rounded()
        if drop > 0 {
            layout.playerFeet.y += drop
            arrangeFollowers()
            layoutPathAndText()
        }
        layoutGiftScenery()
        update()
    }

    fileprivate func layoutPathAndText() {
        let scale = layout.pixelScale
        ground.pathTop = layout.playerFeet.y - findPathHeightAbovePlayer()
        ground.pathBottom = layout.playerFeet.y + Metrics.pathBelowPlayer * scale
        let textWidth = bounds.width - Spacing.screenMargin * 2
        captionLabel.frame = CGRect(x: Spacing.screenMargin, y: ground.pathBottom + Spacing.large, width: textWidth, height: captionLabel.font.lineHeight.rounded(.up))
        ground.artTop = subtitleLabel.frame.maxY + Spacing.extraSmall
        ground.artBottom = captionLabel.frame.minY - Spacing.extraSmall
        let recapHeight = min(recapLabel.sizeThatFits(CGSize(width: textWidth, height: .greatestFiniteMagnitude)).height, (recapLabel.font.lineHeight * 3).rounded(.up))
        recapLabel.frame = CGRect(x: Spacing.screenMargin, y: captionLabel.frame.minY, width: textWidth, height: max(recapHeight, captionLabel.frame.height))
        var textBottom = recapLabel.frame.maxY
        if let badgeLabel = badgeLabel {
            let size = badgeLabel.sizeThatFits(CGSize(width: textWidth, height: .greatestFiniteMagnitude))
            badgeLabel.frame = CGRect(x: ((bounds.width - size.width) / 2).rounded(), y: textBottom + Spacing.small, width: size.width, height: size.height.rounded(.up))
            textBottom = badgeLabel.frame.maxY
        }
        counterLabel.transform = .identity
        counterCaptionLabel.frame = CGRect(x: Spacing.screenMargin, y: textBottom + Spacing.medium, width: textWidth,
                                           height: counterCaptionLabel.font.lineHeight.rounded(.up))
        counterLabel.frame = CGRect(x: Spacing.screenMargin, y: counterCaptionLabel.frame.maxY, width: textWidth, height: counterLabel.font.lineHeight.rounded(.up))
    }

    fileprivate func findPathHeightAbovePlayer() -> CGFloat {
        return (Metrics.pathAbovePlayer + Metrics.followerRowGap * CGFloat(layout.rowCount - 1)) * layout.pixelScale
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
        for view in stage.subviews.sorted(by: { $0.layer.zPosition < $1.layer.zPosition }) {
            stage.bringSubviewToFront(view)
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

    fileprivate func findPhaseTime(_ index: Int) -> CFTimeInterval {
        return phaseTimes[index]
    }

    fileprivate func findPhaseTimes() -> [CFTimeInterval] {
        let proportionalTimes = phases.indices.map(findProportionalPhaseTime)
        guard [.fishing, .headbutt, .rockSmash].contains(style) else { return proportionalTimes }
        return spaceOut(proportionalTimes, by: phaseCatchSpacing, before: revealTime - phaseCatchSpacing)
    }

    fileprivate func spaceOut(_ times: [CFTimeInterval], by spacing: CFTimeInterval, before latest: CFTimeInterval) -> [CFTimeInterval] {
        var spaced = times
        for index in spaced.indices.dropFirst() {
            spaced[index] = max(spaced[index], spaced[index - 1] + spacing)
        }
        for index in spaced.indices.reversed() {
            let bound = index == spaced.indices.last ? latest : spaced[index + 1] - spacing
            spaced[index] = min(spaced[index], bound)
        }
        return spaced
    }

    fileprivate func findProportionalPhaseTime(_ index: Int) -> CFTimeInterval {
        let share = encounters > 0 ? Double(phases[index].foundAt) / Double(encounters) : Double(index + 1) / Double(phases.count + 1)
        let countingSpan = style == .rain ? encounterSpan : revealTime - Timing.intro
        let time = Timing.intro + min(max(share, 0), Metrics.latestPhaseShare) * countingSpan
        return max(time, Timing.intro + attemptLead + (style == .rockSmash ? CFTimeInterval(Metrics.rockSpacing / Metrics.runSpeed) : 0))
    }

    fileprivate func findRegularsCrowdedByPhases() -> Set<Int> {
        guard [.fishing, .headbutt, .rockSmash].contains(style) else { return [] }
        let phaseHooks = phases.indices.map { findPhaseTime($0) }
        let before = style == .rockSmash ? phaseCatchSpacing : attemptInterval
        return Set(regularTimes.indices.filter { index in
            phaseHooks.contains { regularTimes[index] > $0 - before && regularTimes[index] < $0 + phaseLanding + (style == .rockSmash ? phaseCatchSpacing - phaseLanding : 0) }
        })
    }

    fileprivate func findFishingCasts() -> [FishingCast] {
        let regularCasts = regularTimes.indices.filter { !regularsCrowdedByPhases.contains($0) }.map {
            FishingCast(hook: regularTimes[$0], isReeledIn: false, target: regularViews[$0])
        }
        let phaseCasts = phases.indices.map { FishingCast(hook: findPhaseTime($0), isReeledIn: true, target: phaseViews[$0]) }
        return regularCasts + phaseCasts + [FishingCast(hook: revealTime, isReeledIn: true, target: shiny)]
    }

    fileprivate var floatPoint: CGPoint {
        return CGPoint(x: (bounds.width * Metrics.floatPosition).rounded(), y: ground.pathTop - Metrics.floatDepth * layout.pixelScale)
    }

    fileprivate func findReeledFeet(from start: CGPoint, to end: CGPoint, progress: CFTimeInterval) -> (feet: CGPoint, hop: CGFloat) {
        let reel = CGFloat(min(max(progress, 0), 1))
        let feet = CGPoint(x: start.x + (end.x - start.x) * reel, y: start.y + (end.y - start.y) * reel)
        return (feet, -sin(.pi * reel) * Metrics.leapHeight * layout.pixelScale)
    }

    fileprivate func findShakeStart(_ index: Int) -> CFTimeInterval {
        return restTime + Timing.shakePause + Double(index) * (Timing.shake + Timing.shakePause)
    }

    fileprivate func findScrollDistance(at time: CFTimeInterval) -> CGFloat {
        if style == .rockSmash {
            return findRockSmashWalk(at: time).scroll
        }
        guard style == .run || style == .surfing else { return 0 }
        let speed = (style == .surfing ? Metrics.surfSpeed : Metrics.runSpeed) * layout.pixelScale
        guard time > revealTime else { return speed * CGFloat(time) }
        let braking = CGFloat(min(time - revealTime, Timing.stopping))
        return speed * CGFloat(revealTime) + speed * (braking - braking * braking / (2 * CGFloat(Timing.stopping)))
    }

    fileprivate var headPoint: CGPoint {
        return CGPoint(x: layout.playerFeet.x, y: layout.playerFeet.y - player.sheet.frameSizeInPixels.height * layout.pixelScale * Metrics.headHeight)
    }

    // MARK: Field moves

    fileprivate func isEmptyRock(_ index: Int) -> Bool {
        return index % FieldMove.emptyRockEvery == FieldMove.emptyRockEvery - 1
    }

    fileprivate func findRockSmashes() -> [RockSmash] {
        guard style == .rockSmash else { return [] }
        let regularBusy = { (index: Int) in Timing.rockBreakStep * 3 + (self.isEmptyRock(index) ? 0 : Timing.rockPopDelay) }
        let regulars = regularTimes.indices.filter { !regularsCrowdedByPhases.contains($0) }.map { RockSmash(time: regularTimes[$0], busy: regularBusy($0), rock: $0) }
        let phaseSmashes = phases.indices.map { RockSmash(time: findPhaseTime($0), busy: phaseLanding + Timing.phaseFlee, rock: regularTimes.count + $0) }
        let final = RockSmash(time: revealTime, busy: .infinity, rock: regularTimes.count + phases.count)
        return (regulars + phaseSmashes + [final]).sorted { $0.time < $1.time }
    }

    fileprivate func findRockSmashWalk(at time: CFTimeInterval) -> (scroll: CGFloat, isWalking: Bool) {
        let spacing = Metrics.rockSpacing * layout.pixelScale
        var position: CGFloat = 0
        var free: CFTimeInterval = 0
        for (order, smash) in rockSmashes.enumerated() {
            let stop = spacing * CGFloat(order + 1)
            let arrival = smash.time - Timing.smashLead
            if time < arrival {
                guard time > free, arrival > free else { return (position, false) }
                let progress = CGFloat((time - free) / (arrival - free))
                return (position + (stop - position) * progress, true)
            }
            position = stop
            free = smash.time + smash.busy
        }
        return (position, false)
    }

    fileprivate func findRockFeet(ofRock rock: Int, at time: CFTimeInterval) -> CGPoint? {
        guard let order = rockSmashes.firstIndex(where: { $0.rock == rock }) else { return nil }
        let worldX = Metrics.rockSpacing * layout.pixelScale * CGFloat(order + 1) + layout.playerFeet.x + Metrics.rockReach * layout.pixelScale
        return CGPoint(x: worldX - findScrollDistance(at: time), y: layout.playerFeet.y)
    }

    fileprivate func updateRocks(at time: CFTimeInterval) {
        for (rock, view) in rockViews.enumerated() {
            guard let smash = rockSmashes.first(where: { $0.rock == rock }), let feet = findRockFeet(ofRock: rock, at: time) else {
                view.isHidden = true
                continue
            }
            let breakStep = Int(((time - smash.time) / Timing.rockBreakStep).rounded(.down)) + 1
            view.isHidden = breakStep > 3 || feet.x - view.bounds.width > bounds.width
            view.transform = .identity
            view.showFrame(time < smash.time ? 0 : min(breakStep, 3))
            place(view, feet: feet, hop: 0)
            view.layer.zPosition = feet.y - 0.5
        }
    }

    fileprivate func findRunOffFeet(from start: CGPoint, after seconds: CFTimeInterval, speedFactor: CGFloat = 1) -> CGPoint {
        return CGPoint(x: start.x + CGFloat(max(seconds, 0)) * Metrics.runOffSpeed * speedFactor * layout.pixelScale, y: start.y)
    }

    fileprivate func showRunning(_ view: OverworldSpriteView, at time: CFTimeInterval, stagger: CFTimeInterval) {
        view.showFrame(view.sheet.stepFrames[Int((time + stagger) * Timing.companionStepsPerSecond * 2) % view.sheet.stepFrames.count])
    }

    fileprivate func updateSmashedRegular(_ index: Int, at time: CFTimeInterval) {
        let view = regularViews[index]
        let popped = regularTimes[index] + Timing.rockPopDelay
        let running = popped + Timing.smashedStand
        view.transform = .identity
        guard !regularsCrowdedByPhases.contains(index), !isEmptyRock(index), time >= popped, let rockFeet = findRockFeet(ofRock: index, at: time) else {
            view.isHidden = true
            return
        }
        let feet = findRunOffFeet(from: rockFeet, after: time - running)
        view.isHidden = feet.x - view.bounds.width / 2 > bounds.width
        if time < running {
            showIdle(view, at: time, stagger: Double(index) * 0.3)
        } else {
            showRunning(view, at: time, stagger: Double(index) * 0.1)
        }
        place(view, feet: feet, hop: 0)
        popOut(view, progress: (time - popped) / Timing.pop)
    }

    fileprivate var treeFeet: CGPoint {
        return CGPoint(x: layout.playerFeet.x + Metrics.treeReach * layout.pixelScale, y: layout.playerFeet.y - Metrics.treeRootDepth * layout.pixelScale)
    }

    fileprivate var canopyPoint: CGPoint {
        let scale = layout.pixelScale
        return CGPoint(x: treeFeet.x + Metrics.canopyDrop.x * scale, y: treeFeet.y + Metrics.canopyDrop.y * scale)
    }

    fileprivate var droppedFeet: CGPoint {
        return CGPoint(x: layout.playerFeet.x + Metrics.shinyGap * layout.pixelScale, y: layout.playerFeet.y)
    }

    fileprivate func findHeadbuttImpacts() -> [CFTimeInterval] {
        let regulars = regularTimes.indices.filter { !regularsCrowdedByPhases.contains($0) }.map { regularTimes[$0] }
        return regulars + phases.indices.map { findPhaseTime($0) } + [revealTime]
    }

    fileprivate func findCanopyFallFeet(to landing: CGPoint, progress: CFTimeInterval) -> CGPoint {
        let fall = CGFloat(min(max(progress, 0), 1))
        let start = canopyPoint
        return CGPoint(x: start.x + (landing.x - start.x) * fall, y: start.y + (landing.y - start.y) * fall * fall)
    }

    fileprivate func updateTree(at time: CFTimeInterval) {
        guard style == .headbutt, let tree = treeView.image else { return }
        let scale = layout.pixelScale
        let shake = findHeadbuttImpacts().lazy.map { (impact: CFTimeInterval) -> CFTimeInterval in (time - impact) / Timing.treeShake }.first { $0 >= 0 && $0 < 1 }
        let swings = Timing.treeShakesPerSecond * Timing.treeShake
        let sway = shake.map { (progress: CFTimeInterval) -> CGFloat in CGFloat(sin(progress * 2 * Double.pi * swings) * (1 - progress)) } ?? 0
        let reducedSway = UIAccessibility.isReduceMotionEnabled ? 0 : (sway * Metrics.treeShakeDistance * scale * 2).rounded() / 2
        let size = CGSize(width: tree.size.width * tree.scale * scale, height: tree.size.height * tree.scale * scale)
        treeView.frame = CGRect(x: (treeFeet.x - size.width / 2 + reducedSway).rounded(), y: treeFeet.y - size.height, width: size.width, height: size.height)
        treeView.layer.zPosition = treeFeet.y
    }

    fileprivate func findLunge(at time: CFTimeInterval) -> CGFloat {
        guard style == .headbutt, !UIAccessibility.isReduceMotionEnabled else { return 0 }
        let lungeLength = Timing.headbuttLead * 2
        let progress = findHeadbuttImpacts().lazy.map { (impact: CFTimeInterval) -> CFTimeInterval in (time - impact + Timing.headbuttLead) / lungeLength }.first { $0 >= 0 && $0 < 1 }
        guard let progress = progress else { return 0 }
        return CGFloat(sin(Double.pi * progress)) * Metrics.lungeDistance * layout.pixelScale
    }

    fileprivate func updateHeadbuttRegular(_ index: Int, at time: CFTimeInterval) {
        let view = regularViews[index]
        let dropped = regularTimes[index] + Timing.dropDelay
        let landed = dropped + Timing.canopyFall
        let running = landed + Timing.fallenStand
        view.transform = .identity
        let landing = CGPoint(x: droppedFeet.x + CGFloat((index * 37) % 9 - 4) * layout.pixelScale, y: droppedFeet.y + CGFloat(index % 3) * layout.pixelScale)
        let feet = time < landed ? findCanopyFallFeet(to: landing, progress: (time - dropped) / Timing.canopyFall) : findRunOffFeet(from: landing, after: time - running)
        view.isHidden = regularsCrowdedByPhases.contains(index) || time < dropped || feet.x - view.bounds.width / 2 > bounds.width
        guard !view.isHidden else { return }
        if time < running {
            showIdle(view, at: time, stagger: Double(index) * 0.3)
        } else {
            showRunning(view, at: time, stagger: Double(index) * 0.1)
        }
        place(view, feet: feet, hop: 0)
        if time < landed {
            view.layer.zPosition = treeFeet.y + 1
        }
    }

    fileprivate func findSurfacingFeet(_ index: Int, appearingAt appear: CFTimeInterval, at time: CFTimeInterval) -> CGPoint {
        let scale = layout.pixelScale
        let worldX = bounds.width * Metrics.encounterPosition + CGFloat((index * 37) % 9 - 4) * scale + findScrollDistance(at: appear)
        let lane = Metrics.surfacingLanes[index % Metrics.surfacingLanes.count]
        return CGPoint(x: worldX - findScrollDistance(at: time), y: layout.playerFeet.y + lane * scale)
    }

    fileprivate func findSurfBob(at time: CFTimeInterval, stagger: CFTimeInterval) -> CGFloat {
        guard !UIAccessibility.isReduceMotionEnabled else { return 0 }
        return sin((time + stagger) * 2 * .pi * Timing.surfBobsPerSecond) > 0 ? -Metrics.surfBob * layout.pixelScale : 0
    }

    fileprivate func updateSurfacingRegular(_ index: Int, at time: CFTimeInterval) {
        let view = regularViews[index]
        let appear = regularTimes[index]
        let progress = (time - appear) / Timing.surfaced
        view.transform = .identity
        view.isHidden = progress < 0 || progress >= 1
        guard !view.isHidden else { return }
        showIdle(view, at: time, stagger: Double(index) * 0.3)
        let feet = findSurfacingFeet(index, appearingAt: appear, at: time)
        place(view, feet: feet, hop: findSurfBob(at: time, stagger: Double(index) * 0.2))
        popOut(view, progress: (time - appear) / Timing.pop)
        let diving = (progress - 0.75) / 0.25
        if diving > 0 {
            let height = max(1 - CGFloat(diving), 0.01)
            view.transform = CGAffineTransform(translationX: 0, y: view.bounds.height * (1 - height) / 2).scaledBy(x: 1, y: height)
        }
    }

    fileprivate func findSurfingSplashes(at time: CFTimeInterval) -> [PlaybackFishingTackleView.Splash] {
        let regularSplashes = regularTimes.indices.flatMap { index -> [PlaybackFishingTackleView.Splash] in
            let appear = regularTimes[index]
            let dive = appear + Timing.surfaced * 0.85
            return [PlaybackFishingTackleView.Splash(center: findSurfacingFeet(index, appearingAt: appear, at: time), progress: CGFloat((time - appear) / Timing.splash)),
                    PlaybackFishingTackleView.Splash(center: findSurfacingFeet(index, appearingAt: appear, at: time), progress: CGFloat((time - dive) / Timing.splash))]
        }
        let phaseSplashes = phases.indices.map { index in
            PlaybackFishingTackleView.Splash(center: findPhaseRestingFeet(index, at: time), progress: CGFloat((time - findPhaseTime(index)) / Timing.splash))
        }
        let shinySplash = PlaybackFishingTackleView.Splash(center: CGPoint(x: shiny.frame.midX, y: shiny.frame.maxY), progress: CGFloat((time - revealTime) / Timing.splash))
        return regularSplashes + phaseSplashes + [shinySplash] + findBurstSplashes(at: time)
    }

    fileprivate func findPhaseRestingFeet(_ index: Int, at time: CFTimeInterval) -> CGPoint {
        let scale = layout.pixelScale
        let appear = findPhaseTime(index)
        switch style {
        case .fishing:
            return CGPoint(x: bounds.width * Metrics.encounterPosition, y: layout.playerFeet.y)
        case .headbutt:
            return droppedFeet
        case .rockSmash:
            return findRockFeet(ofRock: regularTimes.count + index, at: time) ?? droppedFeet
        case .surfing:
            let worldX = bounds.width * Metrics.encounterPosition + findScrollDistance(at: appear)
            return CGPoint(x: worldX - findScrollDistance(at: time), y: layout.playerFeet.y + Metrics.shinySurfacingLane * scale)
        default:
            let worldX = bounds.width * Metrics.encounterPosition + findScrollDistance(at: appear)
            return CGPoint(x: worldX - findScrollDistance(at: time), y: layout.playerFeet.y - Metrics.grassRise * scale)
        }
    }

    // MARK: Frame

    fileprivate func update() {
        let time = min(elapsed, duration)
        let scale = layout.pixelScale
        let scroll = findScrollDistance(at: time)
        ground.scrollDistance = style == .rain ? ground.findScrollCenteringBuildings() : scroll
        let sceneryTile = Metrics.sceneryTileWidth * scale
        let sceneryDistance = style == .run ? findScrollDistance(at: stopEnd) : bounds.width
        ground.sceneryLength = (sceneryDistance / CGFloat(max(ground.sceneries.count, 1)) / sceneryTile).rounded() * sceneryTile
        ground.elapsed = elapsed
        ground.setNeedsDisplay()
        updateWeather()
        updatePlayer(at: time)
        for index in regularViews.indices {
            switch style {
            case .run: updateRunningRegular(index, at: time, scroll: scroll)
            case .rain: updateFallingRegular(index, at: time)
            case .fishing: updateFishedRegular(index, at: time)
            case .gift: updateGiftedRegular(index, at: time)
            case .headbutt: updateHeadbuttRegular(index, at: time)
            case .rockSmash: updateSmashedRegular(index, at: time)
            case .surfing: updateSurfacingRegular(index, at: time)
            }
        }
        updateTree(at: time)
        updateRocks(at: time)
        for index in phases.indices {
            updatePhase(index, at: time, scroll: scroll)
            updatePhaseBurst(index, at: time)
        }
        updateShiny(at: time, scroll: scroll)
        updateTackle(at: time)
        updateMoment(at: time)
        updateZoom(at: time)
        updateCounter(at: time)
        updateLabels(at: time)

        if elapsed >= duration && !hasFinished {
            hasFinished = true
            onFinished?()
        }
    }

    fileprivate func updateWeather() {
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
    }

    fileprivate func updatePlayer(at time: CFTimeInterval) {
        let isRunning = (style == .run && time < stopEnd) || (style == .rockSmash && findRockSmashWalk(at: time).isWalking)
        let step = player.sheet.stepFrames[Int(time * Timing.playerStepsPerSecond) % player.sheet.stepFrames.count]
        let frame = isRunning ? step : findPlayerFrame(at: time)
        player.showFrame(frame)
        player.transform = .identity
        let surfBob = style == .surfing ? findSurfBob(at: time, stagger: 0) : 0
        place(player, feet: CGPoint(x: layout.playerFeet.x + findLunge(at: time), y: layout.playerFeet.y), hop: findHop(at: time, after: turnTime) + surfBob)
        placeHeldBall(onFrame: frame)
        let isHoldingRod = style == .fishing && isHoldingRod(at: time)
        player.isHidden = isHoldingRod && fishingPlayer != nil
        if let fishingPlayer = fishingPlayer {
            fishingPlayer.isHidden = !isHoldingRod
            fishingPlayer.showFrame(findFishingFrame(at: time))
            place(fishingPlayer, feet: layout.playerFeet, hop: 0)
            if isHoldingRod {
                heldBall.isHidden = true
            }
        }
        if findActiveMoment(at: time) != nil {
            heldBall.isHidden = true
        }
        let hits = style == .rain ? regularTimes.map { $0 + Timing.fall } + [shinyHitTime] + phases.indices.map { findPhaseTime($0) + Timing.fall } : []
        guard let progress = hits.lazy.map({ (time - $0) / Timing.bonk }).first(where: { $0 >= 0 && $0 < 1 }), !UIAccessibility.isReduceMotionEnabled else { return }
        let squash = 1 - (1 - Metrics.bonkSquash) * CGFloat(sin(.pi * progress))
        player.transform = CGAffineTransform(translationX: 0, y: player.bounds.height * (1 - squash) / 2).scaledBy(x: 2 - squash, y: squash)
    }

    fileprivate func placeHeldBall(onFrame frame: Int) {
        guard heldBall.image != nil, let center = player.sheet.heldBallCenters[frame] else {
            heldBall.isHidden = true
            return
        }
        let scale = layout.pixelScale
        let side = CGFloat(player.sheet.heldBallSide) * scale
        heldBall.isHidden = false
        heldBall.frame = CGRect(x: player.frame.minX + (center.x * scale - side / 2).rounded(), y: player.frame.minY + (center.y * scale - side / 2).rounded(),
                                width: side, height: side)
        heldBall.layer.zPosition = player.layer.zPosition + 0.5
    }

    fileprivate func updateRunningRegular(_ index: Int, at time: CFTimeInterval, scroll: CGFloat) {
        let view = regularViews[index]
        let scale = layout.pixelScale
        let appear = regularTimes[index]
        let worldX = bounds.width * Metrics.encounterPosition + CGFloat((index * 37) % 9 - 4) * scale + findScrollDistance(at: appear)
        let isInForeground = index % 2 == 1
        let laneY = isInForeground ? Metrics.foregroundDrop : -Metrics.grassRise + CGFloat(index % 4 / 2) * 2
        let feet = CGPoint(x: worldX - scroll, y: layout.playerFeet.y + laneY * scale)
        view.isHidden = time < appear || feet.x < -view.bounds.width
        showIdle(view, at: time, stagger: Double(index) * 0.3)
        view.transform = .identity
        place(view, feet: feet, hop: 0)
        popOut(view, progress: (time - appear) / Timing.pop)
        absorb(view, progress: (time - revealTime) / Timing.pop)
    }

    fileprivate func updateFallingRegular(_ index: Int, at time: CFTimeInterval) {
        let view = regularViews[index]
        let drop = regularTimes[index]
        let fallProgress = (time - drop) / Timing.fall
        let bounceProgress = (time - drop - Timing.fall) / Timing.bounceAway
        view.isHidden = fallProgress < 0 || bounceProgress >= 1
        guard !view.isHidden else { return }
        showIdle(view, at: time, stagger: Double(index) * 0.3)
        view.transform = .identity
        let jitter = CGFloat((index * 53) % 9 - 4) / 4 * Metrics.headJitter * layout.pixelScale
        let direction: CGFloat = (index * 7 + 3) % 4 < 2 ? -1 : 1
        let reach = 0.7 + CGFloat((index * 29) % 7) / 10
        place(view, feet: findFallingFeet(fall: fallProgress, bounce: bounceProgress, jitter: jitter, direction: direction, reach: reach), hop: 0)
        view.layer.zPosition = layout.playerFeet.y + 5 + CGFloat(index)
    }

    fileprivate func updateGiftedRegular(_ index: Int, at time: CFTimeInterval) {
        let view = regularViews[index]
        let landed = regularTimes[index] + Timing.giftToss
        let walk = (time - landed - Timing.giftedStand) / Timing.giftedWalkOff
        view.transform = .identity
        view.isHidden = time < landed || walk >= 1
        guard !view.isHidden else { return }
        if walk > 0 {
            view.showFrame(view.sheet.stepFrames[Int(time * Timing.companionStepsPerSecond * 1.5) % view.sheet.stepFrames.count])
        } else {
            showIdle(view, at: time, stagger: 0)
        }
        place(view, feet: CGPoint(x: giftedFeet.x + CGFloat(max(walk, 0)) * Metrics.fleeDistance * layout.pixelScale, y: giftedFeet.y), hop: 0)
        popOut(view, progress: (time - landed) / Timing.pop)
    }

    fileprivate func updateFishedRegular(_ index: Int, at time: CFTimeInterval) {
        let view = regularViews[index]
        let leap = (time - regularTimes[index]) / Timing.leap
        view.isHidden = regularsCrowdedByPhases.contains(index) || leap < 0 || leap >= 1
        guard !view.isHidden else { return }
        showIdle(view, at: time, stagger: Double(index) * 0.3)
        view.transform = .identity
        let scale = layout.pixelScale
        let float = floatPoint
        place(view, feet: CGPoint(x: float.x + CGFloat(leap) * Metrics.leapDrift * scale, y: float.y), hop: -CGFloat(sin(.pi * leap)) * Metrics.leapHeight * scale)
    }

    fileprivate var burstsLandOnGround: Bool {
        return style == .headbutt || style == .rockSmash
    }

    fileprivate func findBurstLeap(phase: Int, member: Int) -> BurstLeap {
        let count = phaseBurstViews[phase].count
        let spread = count > 1 ? CGFloat(member) / CGFloat(count - 1) : 0.5
        let jitter = CGFloat((phase * 37 + member * 11) % 5 - 2) * Metrics.burstDriftJitter
        let apex = Metrics.burstLowestApex + CGFloat((member * 29 + phase * 13) % 4) * Metrics.burstApexStep
        let depths = burstsLandOnGround ? Metrics.groundBurstLandingDepths : Metrics.burstLandingDepths
        let depth = depths[(member + phase) % depths.count] + (style == .headbutt ? -Metrics.canopyDrop.y : 0)
        return BurstLeap(driftPerSecond: Metrics.burstSlowestDrift + spread * Metrics.burstDriftRange + jitter, apex: apex, landingDepth: depth)
    }

    fileprivate func findBurstStart(of phase: Int) -> CFTimeInterval {
        switch style {
        case .headbutt: return findPhaseTime(phase) + Timing.dropDelay
        case .rockSmash: return findPhaseTime(phase) + Timing.rockPopDelay
        default: return findPhaseTime(phase)
        }
    }

    fileprivate func findBurstOrigin(of phase: Int, at time: CFTimeInterval) -> CGPoint {
        switch style {
        case .headbutt: return canopyPoint
        case .rockSmash, .surfing: return findPhaseRestingFeet(phase, at: time)
        default: return floatPoint
        }
    }

    fileprivate func findBurstFeet(of leap: BurstLeap, phase: Int, member: Int, at time: CFTimeInterval) -> CGPoint {
        let seconds = time - findBurstStart(of: phase)
        let origin = findBurstOrigin(of: phase, at: time)
        let airborne = min(max(seconds, 0), leap.airtime)
        let flight = CGFloat(airborne / leap.airtime)
        let landed = CGPoint(x: origin.x + leap.driftPerSecond * CGFloat(airborne) * layout.pixelScale, y: origin.y + leap.landingDepth * flight * layout.pixelScale)
        guard burstsLandOnGround else {
            return CGPoint(x: origin.x + leap.driftPerSecond * CGFloat(max(seconds, 0)) * layout.pixelScale, y: landed.y)
        }
        return findRunOffFeet(from: landed, after: seconds - leap.airtime - Timing.fallenStand, speedFactor: 0.8 + CGFloat((phase + member) % 3) * 0.2)
    }

    fileprivate func updatePhaseBurst(_ index: Int, at time: CFTimeInterval) {
        let sinceStart = time - findBurstStart(of: index)
        let scale = layout.pixelScale
        for (member, view) in phaseBurstViews[index].enumerated() {
            let leap = findBurstLeap(phase: index, member: member)
            view.transform = .identity
            let feet = findBurstFeet(of: leap, phase: index, member: member, at: time)
            let isUnderwater = !burstsLandOnGround && sinceStart >= leap.airtime
            view.isHidden = sinceStart < 0 || isUnderwater || feet.x - view.bounds.width / 2 > bounds.width || feet.x + view.bounds.width / 2 < 0
            guard !view.isHidden else { continue }
            let isAirborne = sinceStart < leap.airtime
            let isStanding = burstsLandOnGround && !isAirborne && sinceStart < leap.airtime + Timing.fallenStand
            if isStanding {
                showIdle(view, at: time, stagger: Double(member) * 0.3)
            } else {
                showRunning(view, at: time, stagger: Double(member) * 0.07)
            }
            place(view, feet: feet, hop: isAirborne ? -leap.findHeight(after: sinceStart) * scale : 0)
            if style == .headbutt && isAirborne {
                view.layer.zPosition = treeFeet.y + 1
            } else {
                popOut(view, progress: sinceStart / Timing.pop)
            }
        }
    }

    fileprivate func findBurstSplashes(at time: CFTimeInterval) -> [PlaybackFishingTackleView.Splash] {
        guard !burstsLandOnGround else { return [] }
        return phaseBurstViews.indices.flatMap { index in
            phaseBurstViews[index].indices.compactMap { member -> PlaybackFishingTackleView.Splash? in
                let leap = findBurstLeap(phase: index, member: member)
                let landingTime = findBurstStart(of: index) + leap.airtime
                let landing = findBurstFeet(of: leap, phase: index, member: member, at: min(time, landingTime))
                guard landing.x < bounds.width else { return nil }
                return PlaybackFishingTackleView.Splash(center: landing, progress: CGFloat((time - landingTime) / Timing.splash))
            }
        }
    }

    fileprivate func isHoldingRod(at time: CFTimeInterval) -> Bool {
        return time < throwTime - Timing.throwGesture / 2
    }

    fileprivate func findActiveCast(at time: CFTimeInterval) -> FishingCast? {
        return findFishingCasts().first { time >= $0.hook - Timing.castLead && time < $0.hook + ($0.isReeledIn ? Timing.reel : Timing.lineSnap) }
    }

    fileprivate func findFishingFrame(at time: CFTimeInterval) -> Int {
        guard let cast = findActiveCast(at: time), time < cast.hook else { return Metrics.rodRaisedFrame }
        let sinceCast = time - (cast.hook - Timing.castLead)
        if sinceCast < Timing.castWindUp { return Metrics.windUpFrame }
        if sinceCast < Timing.castSwing { return Metrics.swingFrame }
        return sinceCast < Timing.castSwing + Timing.castFlight ? Metrics.rodRaisedFrame : Metrics.lineOutFrame
    }

    fileprivate func findRodTip(at time: CFTimeInterval) -> CGPoint? {
        let scale = layout.pixelScale
        if let fishingPlayer = fishingPlayer {
            return fishingPlayer.sheet.rodTips[findFishingFrame(at: time)].map {
                CGPoint(x: fishingPlayer.frame.minX + ($0.x + 0.5) * scale, y: fishingPlayer.frame.minY + ($0.y + 0.5) * scale)
            }
        }
        let hand = CGPoint(x: player.frame.minX + Metrics.rodHand.x * scale, y: player.frame.minY + Metrics.rodHand.y * scale)
        return CGPoint(x: hand.x + Metrics.rodReach.x * scale, y: hand.y + Metrics.rodReach.y * scale)
    }

    fileprivate func updateTackle(at time: CFTimeInterval) {
        if style == .surfing {
            tackle.splashes = findSurfingSplashes(at: time)
            tackle.layer.zPosition = layout.playerFeet.y + 0.25
            tackle.setNeedsDisplay()
        }
        guard style == .fishing else { return }
        let scale = layout.pixelScale
        let holdsRod = isHoldingRod(at: time)
        let hand = CGPoint(x: player.frame.minX + Metrics.rodHand.x * scale, y: player.frame.minY + Metrics.rodHand.y * scale)
        let float = floatPoint
        let casts = findFishingCasts()
        let rodTip = holdsRod ? findRodTip(at: time) : nil
        tackle.rod = holdsRod && fishingPlayer == nil ? rodTip.map { (hand, $0) } : nil
        tackle.lineStart = rodTip
        tackle.lineEnd = nil
        tackle.showsFloat = false
        if let rodTip = rodTip, let cast = findActiveCast(at: time) {
            if time < cast.hook {
                let sinceCast = time - (cast.hook - Timing.castLead)
                let flight = CGFloat(min(max((sinceCast - Timing.castSwing) / Timing.castFlight, 0), 1))
                let isBiting = time >= cast.hook - Timing.bite
                let isBobbing = flight >= 1 && sin(sinceCast * 2 * .pi * Timing.floatBobsPerSecond) > 0
                let sink = (isBiting ? Metrics.floatBob * 2 : (isBobbing ? Metrics.floatBob : 0)) * scale
                tackle.lineEnd = CGPoint(x: rodTip.x + (float.x - rodTip.x) * flight,
                                         y: rodTip.y + (float.y - rodTip.y) * flight - sin(.pi * flight) * Metrics.castArc * scale + sink)
                tackle.showsFloat = true
            } else {
                tackle.lineEnd = cast.target.center
            }
        }
        tackle.splashes = casts.flatMap { cast -> [PlaybackFishingTackleView.Splash] in
            let surfacing = PlaybackFishingTackleView.Splash(center: float, progress: CGFloat((time - cast.hook) / Timing.splash))
            guard !cast.isReeledIn else { return [surfacing] }
            let diving = PlaybackFishingTackleView.Splash(center: CGPoint(x: float.x + Metrics.leapDrift * scale, y: float.y),
                                                          progress: CGFloat((time - cast.hook - Timing.leap) / Timing.splash))
            return [surfacing, diving]
        } + findBurstSplashes(at: time)
        tackle.layer.zPosition = layout.playerFeet.y + 0.25
        tackle.setNeedsDisplay()
    }

    fileprivate func findFallingFeet(fall: CFTimeInterval, bounce: CFTimeInterval, jitter: CGFloat, direction: CGFloat, reach: CGFloat) -> CGPoint {
        let scale = layout.pixelScale
        let head = CGPoint(x: headPoint.x + jitter, y: headPoint.y)
        if bounce < 0 {
            let p = CGFloat(min(max(fall, 0), 1))
            return CGPoint(x: head.x, y: -Metrics.ballSize * scale + (head.y + Metrics.ballSize * scale) * p * p)
        }
        let q = CGFloat(bounce)
        return CGPoint(x: head.x + direction * reach * Metrics.bounceDistance * scale * q * 2,
                       y: head.y - Metrics.bounceRise * scale * q + Metrics.bounceFall * scale * q * q)
    }

    fileprivate func arrangeFollowers() {
        let scale = layout.pixelScale
        let caught = phases.indices.filter { !phases[$0].gotAway }
        guard !caught.isEmpty else { return }
        let isLarge = { (index: Int) in self.phases[index].sheet.frameSizeInPixels.width > 32 }
        let place = { (rows: Int, factor: CGFloat) -> [Int: CGPoint] in
            var cursors = (0..<rows).map { row in self.layout.playerFeet.x - (row % 2 == 1 ? Metrics.followerSpacing * scale / 2 : 0) }
            var feet = [Int: CGPoint]()
            for (order, index) in caught.enumerated() {
                let row = order % rows
                cursors[row] -= (isLarge(index) ? Metrics.largeFollowerSpacing : Metrics.followerSpacing) * scale * factor
                feet[index] = CGPoint(x: cursors[row].rounded(), y: self.layout.playerFeet.y - CGFloat(row) * Metrics.followerRowGap * scale)
            }
            return feet
        }
        let fits = { (feet: [Int: CGPoint]) in
            feet.allSatisfy { index, point in
                point.x - (isLarge(index) ? Metrics.largeFollowerHalfWidth : Metrics.followerHalfWidth) * scale >= Spacing.screenMargin
            }
        }
        let basePlayerX = layout.playerFeet.x
        let furthestPlayerX = style == .run ? bounds.width - Spacing.screenMargin - (Metrics.shinyGap + Metrics.largeFollowerHalfWidth) * scale : basePlayerX
        let playerPositions = stride(from: basePlayerX, through: max(furthestPlayerX, basePlayerX), by: 4 * scale).map { $0.rounded() }
        for rows in 1...Metrics.maximumFollowerRows {
            for playerX in playerPositions {
                layout.playerFeet.x = playerX
                let feet = place(rows, 1)
                if fits(feet) {
                    layout.followerFeet = feet
                    layout.rowCount = min(rows, caught.count)
                    return
                }
            }
        }
        layout.playerFeet.x = playerPositions.last ?? basePlayerX
        var factor: CGFloat = 1
        var feet = place(Metrics.maximumFollowerRows, factor)
        while !fits(feet) && factor > Metrics.tightestSpacingFactor {
            factor -= 0.05
            feet = place(Metrics.maximumFollowerRows, factor)
        }
        layout.followerFeet = feet
        layout.rowCount = Metrics.maximumFollowerRows
    }

    fileprivate func updatePhase(_ index: Int, at time: CFTimeInterval, scroll: CGFloat) {
        let scale = layout.pixelScale
        let view = phaseViews[index]
        let ball = phaseBalls[index]
        let appear = findPhaseTime(index)
        let fled = phases[index].gotAway
        let slot = layout.followerFeet[index] ?? layout.playerFeet
        let followerHop = findHop(at: time, after: turnTime + Double(index + 1) * 0.06)
        view.transform = .identity
        if style == .rain {
            let hit = appear + Timing.fall
            let settled = hit + Timing.shinyBounce
            ball.isHidden = true
            if fled {
                let bounce = (time - hit) / Timing.bounceAway
                view.isHidden = time < appear || bounce >= 1
                showIdle(view, at: time, stagger: 0)
                place(view, feet: findFallingFeet(fall: (time - appear) / Timing.fall, bounce: bounce, jitter: 0, direction: index % 2 == 0 ? 1 : -1, reach: 1.2), hop: 0)
                view.layer.zPosition = layout.playerFeet.y + 50
                placeSparkle(phaseSparkles[index], over: view, progress: findSparkleProgress(at: time, triggers: [appear]))
                return
            }
            view.isHidden = time < appear
            if time < hit {
                showIdle(view, at: time, stagger: 0)
                place(view, feet: findFallingFeet(fall: (time - appear) / Timing.fall, bounce: -1, jitter: 0, direction: 0, reach: 0), hop: 0)
                view.layer.zPosition = layout.playerFeet.y + 50
            } else {
                let q = CGFloat(min((time - hit) / Timing.shinyBounce, 1))
                view.showFrame(findStandingFrame(of: view, at: time, stagger: Double(index) * 0.2))
                let feet = CGPoint(x: headPoint.x + (slot.x - headPoint.x) * q, y: headPoint.y + (slot.y - headPoint.y) * q)
                place(view, feet: feet, hop: -sin(.pi * q) * Metrics.shinyBounceArc * scale + followerHop)
            }
            placeSparkle(phaseSparkles[index], over: view, progress: findSparkleProgress(at: time, triggers: [appear, settled]))
            return
        }
        let reeledIn = appear + phaseArrivalDelay
        let thrown = reeledIn + Timing.phaseThrowDelay
        let landed = thrown + Timing.ballFlight
        let joined = landed + Timing.absorb
        let shakeStart = joined + Timing.phaseShakeDelay
        let breakFree = shakeStart + Timing.phaseShake + Timing.phaseShakeDelay
        let restingFeet = findPhaseRestingFeet(index, at: time)
        let reeled = findReeledFeet(from: floatPoint, to: restingFeet, progress: (time - appear) / Timing.reel)
        let wildFeet: CGPoint
        let wildHop: CGFloat
        let surfaced: CFTimeInterval
        switch style {
        case .fishing:
            (wildFeet, wildHop, surfaced) = (reeled.feet, reeled.hop, appear)
        case .headbutt:
            let falling = findCanopyFallFeet(to: restingFeet, progress: (time - appear - Timing.dropDelay) / Timing.canopyFall)
            (wildFeet, wildHop, surfaced) = (time < reeledIn ? falling : restingFeet, 0, appear + Timing.dropDelay)
        case .rockSmash:
            (wildFeet, wildHop, surfaced) = (restingFeet, 0, appear + Timing.rockPopDelay)
        case .surfing:
            (wildFeet, wildHop, surfaced) = (restingFeet, findSurfBob(at: time, stagger: Double(index) * 0.2), appear)
        default:
            (wildFeet, wildHop, surfaced) = (restingFeet, 0, appear)
        }
        let ballSize = Metrics.ballSize * scale
        if time < joined {
            view.isHidden = time < surfaced
            showIdle(view, at: time, stagger: 0)
            place(view, feet: wildFeet, hop: wildHop)
            if style == .headbutt && time < reeledIn {
                view.layer.zPosition = treeFeet.y + 1
            } else {
                popOut(view, progress: (time - surfaced) / Timing.pop)
            }
            absorb(view, progress: (time - landed) / Timing.absorb)
        } else if fled {
            let flee = CGFloat((time - breakFree) / Timing.phaseFlee)
            view.isHidden = time < breakFree || flee >= 1
            let step = view.sheet.stepFrames[Int(time * Timing.companionStepsPerSecond * 1.5) % view.sheet.stepFrames.count]
            view.showFrame(step)
            place(view, feet: CGPoint(x: wildFeet.x + max(flee, 0) * Metrics.fleeDistance * scale, y: wildFeet.y), hop: 0)
            popOut(view, progress: (time - breakFree) / Timing.pop)
        } else {
            view.isHidden = false
            let step = view.sheet.stepFrames[Int((time + Double(index) * 0.13) * Timing.companionStepsPerSecond) % view.sheet.stepFrames.count]
            view.showFrame(time < stopEnd ? step : findStandingFrame(of: view, at: time, stagger: Double(index) * 0.2))
            place(view, feet: slot, hop: followerHop)
            popOut(view, progress: (time - joined) / Timing.pop)
        }
        let landingFeet = findPhaseRestingFeet(index, at: landed)
        if time < landed || !fled {
            placeThrownBall(ball, target: landingFeet, progress: (time - thrown) / Timing.ballFlight)
        } else {
            ball.isHidden = time >= breakFree || ball.image == nil
            ball.transform = .identity
            ball.bounds = CGRect(x: 0, y: 0, width: ballSize, height: ballSize)
            ball.center = CGPoint(x: wildFeet.x, y: wildFeet.y)
            let shake = (time - shakeStart) / Timing.phaseShake
            let angle = shake >= 0 && shake < 1 && !UIAccessibility.isReduceMotionEnabled ? CGFloat(sin(2 * .pi * shake)) * Metrics.shakeAngle : 0
            ball.transform = CGAffineTransform(rotationAngle: angle)
            ball.layer.zPosition = wildFeet.y + 1
        }
        placeSparkle(phaseSparkles[index], over: view, progress: findSparkleProgress(at: time, triggers: fled ? [appear] : [appear, joined]))
    }

    fileprivate func updateShiny(at time: CFTimeInterval, scroll: CGFloat) {
        let scale = layout.pixelScale
        let restingX = layout.playerFeet.x + (style == .rockSmash ? Metrics.rockReach : Metrics.shinyGap) * scale
        let wildFeet = CGPoint(x: restingX + findScrollDistance(at: stopEnd) - scroll, y: layout.playerFeet.y)
        let ballSize = Metrics.ballSize * scale
        shiny.transform = .identity
        shinyBall.transform = .identity
        if style == .rain && time < revealTime {
            shiny.isHidden = time < shinyDropTime
            showIdle(shiny, at: time, stagger: 0)
            if time < shinyHitTime {
                let p = CGFloat(min(max((time - shinyDropTime) / Timing.shinyFall, 0), 1))
                place(shiny, feet: CGPoint(x: headPoint.x, y: -shiny.bounds.height + (headPoint.y + shiny.bounds.height) * p * p), hop: 0)
                shiny.layer.zPosition = layout.playerFeet.y + 100
            } else {
                let q = CGFloat(min((time - shinyHitTime) / Timing.shinyBounce, 1))
                let feet = CGPoint(x: headPoint.x + (wildFeet.x - headPoint.x) * q, y: headPoint.y + (wildFeet.y - headPoint.y) * q)
                place(shiny, feet: feet, hop: -sin(.pi * q) * Metrics.shinyBounceArc * scale)
            }
        } else if time < releaseTime {
            let surfaced = revealTime + (style == .headbutt ? Timing.dropDelay : (style == .rockSmash ? Timing.rockPopDelay : 0))
            let landed = surfaced + (style == .headbutt ? Timing.canopyFall : 0)
            shiny.isHidden = style == .gift || (time < surfaced && style != .rain)
            showIdle(shiny, at: time, stagger: 0)
            let reeled = findReeledFeet(from: floatPoint, to: wildFeet, progress: (time - revealTime) / Timing.reel)
            switch style {
            case .fishing:
                place(shiny, feet: reeled.feet, hop: reeled.hop)
            case .headbutt where time < landed:
                place(shiny, feet: findCanopyFallFeet(to: wildFeet, progress: (time - surfaced) / Timing.canopyFall), hop: 0)
                shiny.layer.zPosition = treeFeet.y + 1
            case .surfing:
                place(shiny, feet: wildFeet, hop: findSurfBob(at: time, stagger: 0.1))
            default:
                place(shiny, feet: wildFeet, hop: 0)
            }
            if style != .rain && style != .headbutt {
                popOut(shiny, progress: (time - surfaced) / Timing.pop)
            }
            absorb(shiny, progress: (time - landTime) / Timing.absorb)
        } else if gotAway {
            let fleeProgress = CGFloat(min(max((time - joinStart) / Timing.flee, 0), 1))
            shiny.isHidden = fleeProgress >= 1
            let step = shiny.sheet.stepFrames[Int(time * Timing.companionStepsPerSecond * 1.5) % shiny.sheet.stepFrames.count]
            shiny.showFrame(time < joinStart ? shiny.sheet.forwardFrame : step)
            place(shiny, feet: CGPoint(x: wildFeet.x + fleeProgress * Metrics.fleeDistance * scale, y: wildFeet.y), hop: 0)
            popOut(shiny, progress: (time - releaseTime) / Timing.pop)
        } else {
            shiny.isHidden = false
            let walk = CGFloat(min(max((time - joinStart) / Timing.joinWalk, 0), 1))
            let besideX = layout.playerFeet.x + Metrics.besidePlayer * scale
            let arc = -sin(.pi * walk) * Metrics.joinArc * scale
            shiny.showFrame(findStandingFrame(of: shiny, at: time, stagger: 0.1))
            let feet = CGPoint(x: wildFeet.x + (besideX - wildFeet.x) * walk, y: wildFeet.y)
            let hop = arc + findHop(at: time, after: turnTime + 0.06)
            place(shiny, feet: feet, hop: hop)
            popOut(shiny, progress: (time - releaseTime) / Timing.pop)
            updateEvolution(at: time, feet: feet, hop: hop)
        }
        if gotAway || time < releaseTime {
            (stageViews + silhouetteViews).forEach { $0.isHidden = true }
        }
        if time < throwTime, let restingFeet = giftBallFeet {
            if let gift = findTossedGift(at: time) {
                placeThrownBall(shinyBall, target: giftedFeet, progress: (time - regularTimes[gift]) / Timing.giftToss)
            } else {
                placeGiftBall(on: restingFeet)
            }
        } else if time < landTime {
            placeThrownBall(shinyBall, target: wildFeet, progress: (time - throwTime) / Timing.ballFlight)
        } else {
            shinyBall.isHidden = time >= releaseTime || shinyBall.image == nil
            let dropProgress = CGFloat(min(max((time - landTime - Timing.absorb) / Timing.drop, 0), 1))
            let lift = shiny.bounds.height * 0.4
            let airborne = time < landTime + Timing.absorb ? lift : (1 - dropProgress) * lift
            let bounce = dropProgress > 0.6 ? sin(.pi * (dropProgress - 0.6) / 0.4) * Metrics.dropBounce * scale : 0
            shinyBall.bounds = CGRect(x: 0, y: 0, width: ballSize, height: ballSize)
            shinyBall.center = CGPoint(x: wildFeet.x, y: wildFeet.y - airborne - bounce)
            shinyBall.transform = CGAffineTransform(rotationAngle: findShakeAngle(at: time))
            shinyBall.layer.zPosition = wildFeet.y + 1
        }
        let evolvedView = stageViews.last { !$0.isHidden } ?? shiny
        let sparkleTarget: UIView = time >= clickTime && time < releaseTime && !gotAway ? shinyBall : (shiny.isHidden ? evolvedView : shiny)
        let evolved = (0..<evolutionSteps).map { findNoticeStart($0) + Timing.evolvingNotice + Timing.whitening + Timing.morph }
        let triggers = gotAway ? [] : [clickTime] + evolved + [turnTime]
        placeSparkle(shinySparkle, over: sparkleTarget, progress: findSparkleProgress(at: time, triggers: triggers))
        placeBurst(over: shiny, progress: (time - burstTime) / Timing.shinyBurst)
    }

    fileprivate func findMomentLength(ofStep step: Int) -> CFTimeInterval {
        return stages.indices.contains(step + 1) && stages[step + 1].moment != nil ? Timing.evolutionMoment : 0
    }

    fileprivate func findEvolutionStepStart(_ step: Int) -> CFTimeInterval {
        return evolutionStart + (0..<step).reduce(0) { $0 + findMomentLength(ofStep: $1) + evolutionStepLength }
    }

    fileprivate func findNoticeStart(_ step: Int) -> CFTimeInterval {
        return findEvolutionStepStart(step) + findMomentLength(ofStep: step)
    }

    fileprivate func findActiveMoment(at time: CFTimeInterval) -> (step: Int, moment: EvolutionMoment, progress: CGFloat)? {
        guard !gotAway else { return nil }
        for step in 0..<evolutionSteps {
            let start = findEvolutionStepStart(step)
            let length = findMomentLength(ofStep: step)
            guard length > 0, time >= start, time < start + length, let moment = stages[step + 1].moment else { continue }
            return (step, moment, CGFloat((time - start) / length))
        }
        return nil
    }

    fileprivate func findEvolutionLook(at time: CFTimeInterval) -> (stage: Int, isSilhouette: Bool) {
        for step in 0..<evolutionSteps {
            let whitening = findNoticeStart(step) + Timing.evolvingNotice
            let morphing = whitening + Timing.whitening
            let evolved = morphing + Timing.morph
            if time < whitening { return (step, false) }
            if time < morphing { return (step, true) }
            if time < evolved {
                let progress = (time - morphing) / Timing.morph
                let rate = Timing.slowestFlicker + (Timing.fastestFlicker - Timing.slowestFlicker) * progress * progress
                let flips = Int((time - morphing) * rate)
                return (flips % 2 == 0 ? step : step + 1, true)
            }
            if step == evolutionSteps - 1 || time < findEvolutionStepStart(step + 1) { return (step + 1, false) }
        }
        return (evolutionSteps, false)
    }

    fileprivate func updateEvolution(at time: CFTimeInterval, feet: CGPoint, hop: CGFloat) {
        let look = time >= evolutionStart && evolutionSteps > 0 ? findEvolutionLook(at: time) : (stage: 0, isSilhouette: false)
        shiny.isHidden = look.stage != 0 || look.isSilhouette
        for (index, view) in stageViews.enumerated() {
            view.isHidden = index == 0 || index != look.stage || look.isSilhouette
            guard !view.isHidden else { continue }
            view.transform = .identity
            view.showFrame(findStandingFrame(of: view, at: time, stagger: 0.1))
            place(view, feet: feet, hop: hop)
        }
        for (index, view) in silhouetteViews.enumerated() {
            view.isHidden = index != look.stage || !look.isSilhouette
            guard !view.isHidden else { continue }
            view.transform = .identity
            view.showFrame(view.sheet.forwardFrame)
            place(view, feet: feet, hop: hop)
        }
    }

    fileprivate func findShakeAngle(at time: CFTimeInterval) -> CGFloat {
        guard !UIAccessibility.isReduceMotionEnabled else { return 0 }
        for index in 0..<shakeCount {
            let progress = (time - findShakeStart(index)) / Timing.shake
            if progress >= 0 && progress < 1 {
                return CGFloat(sin(2 * .pi * progress)) * Metrics.shakeAngle
            }
        }
        return 0
    }

    fileprivate func updateZoom(at time: CFTimeInterval) {
        stage.transform = .identity
        guard !UIAccessibility.isReduceMotionEnabled, time >= findShakeStart(0) else { return }
        let reached = (0..<shakeCount).reduce(CGFloat(0)) { total, index in
            total + CGFloat(min(max((time - findShakeStart(index)) / Timing.zoomIn, 0), 1))
        }
        let easedOut = CGFloat(min(max((time - releaseTime) / Timing.zoomOut, 0), 1))
        let zoom = 1 + Metrics.zoomPerShake * reached * (1 - easedOut)
        guard zoom > 1 else { return }
        let focus = CGPoint(x: shinyBall.center.x, y: shinyBall.center.y - Metrics.ballSize * layout.pixelScale / 2)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        stage.transform = CGAffineTransform(translationX: (focus.x - center.x) * (1 - zoom), y: (focus.y - center.y) * (1 - zoom)).scaledBy(x: zoom, y: zoom)
    }

    fileprivate func updateCounter(at time: CFTimeInterval) {
        let share: Double
        let pops: [CFTimeInterval]
        switch style {
        case .run, .fishing, .gift, .headbutt, .rockSmash, .surfing:
            share = min(max((time - Timing.intro) / (revealTime - Timing.intro), 0), 1)
            let shownRegularTimes = regularTimes.indices.filter { !regularsCrowdedByPhases.contains($0) && !(style == .rockSmash && isEmptyRock($0)) }.map { regularTimes[$0] }
            pops = (shownRegularTimes + phases.indices.map { findPhaseTime($0) } + [revealTime]).sorted()
        case .rain:
            let hits = regularTimes.map { $0 + Timing.fall }
            let landed = hits.filter { $0 <= time }.count
            share = time >= shinyHitTime ? 1 : Double(landed) / Double(hits.count + 1)
            pops = hits + [shinyHitTime]
        }
        counterLabel.text = Int((Double(encounters) * share).rounded()).grouped
        let latestPop = pops.last { $0 <= time }
        let popProgress = latestPop.map { (time - $0) / Timing.counterPop } ?? 1
        let isPopping = popProgress < 1 && !UIAccessibility.isReduceMotionEnabled
        let popScale = isPopping ? 1 + Metrics.counterPopScale * CGFloat(sin(Double.pi * popProgress)) : 1
        counterLabel.transform = CGAffineTransform(scaleX: popScale, y: popScale)
        counterLabel.textColor = isPopping ? Color.accent : Color.textPrimary
    }

    fileprivate func updateLabels(at time: CFTimeInterval) {
        let appearance = style == .rain ? shinyHitTime : revealTime
        if let step = (0..<evolutionSteps).last(where: { findEvolutionStepStart($0) <= time }) {
            let evolved = time >= findNoticeStart(step) + Timing.evolvingNotice + Timing.whitening + Timing.morph
            if time < findNoticeStart(step), let caption = stages[step + 1].momentCaption {
                captionLabel.text = caption
            } else {
                captionLabel.text = evolved ? "Congratulations! Your \(stages[step].name) evolved into \(stages[step + 1].name)!" : "What? \(stages[step].name) is evolving!"
            }
        } else if let giftArt = giftArt, time >= revealTime {
            captionLabel.text = "You \(giftArt.giftVerb) a shiny \(shinyName)!"
        } else if time >= releaseTime {
            captionLabel.text = gotAway ? "Oh no! \(shinyName) broke free!" : "Gotcha! \(shinyName) was caught!"
        } else if time >= appearance {
            captionLabel.text = "A wild shiny \(shinyName) appeared!"
        } else {
            captionLabel.text = nil
        }
        captionLabel.alpha = 1 - min(max(CGFloat((time - endCardStart) / Timing.fade), 0), 1)
        titleLabel.alpha = min(CGFloat(time / Timing.intro), 1)
        subtitleLabel.alpha = min(max(CGFloat((time - endCardStart) / Timing.fade), 0), 1)
        recapLabel.alpha = subtitleLabel.alpha
        badgeLabel?.alpha = subtitleLabel.alpha
    }

    // MARK: Sprites

    fileprivate func findPlayerFrame(at time: CFTimeInterval) -> Int {
        let raising = player.sheet.ballRaisingFrames
        if let active = findActiveMoment(at: time), case .useItem = active.moment, active.progress < 0.5, let raised = raising.last {
            return raised
        }
        if time < turnTime {
            let throwTimes = style == .gift ? regularTimes + [throwTime] : [throwTime]
            let isThrowing = throwTimes.contains { time >= $0 - Timing.throwGesture / 2 && time < $0 + Timing.throwGesture / 2 }
            let isFishing = style == .fishing && time < throwTime
            let waitingFrame = isFishing ? player.sheet.stepFrames.first ?? player.sheet.forwardFrame : player.sheet.forwardFrame
            let isSmashing = rockSmashes.contains { time >= $0.time - Timing.smashLead && time < $0.time - Timing.smashLead + Timing.smashPose }
            return isThrowing || isSmashing ? raising.first ?? player.sheet.forwardFrame : waitingFrame
        }
        let raisingSteps = Int(((time - turnTime) / Timing.ballRaiseStep).rounded(.down))
        guard !gotAway, raisingSteps > 0, !raising.isEmpty else { return player.sheet.forwardFrame }
        return raising[min(raisingSteps, raising.count) - 1]
    }

    fileprivate func showIdle(_ view: OverworldSpriteView, at time: CFTimeInterval, stagger: CFTimeInterval) {
        guard !view.sheet.idleFrames.isEmpty else {
            view.showFrame(view.sheet.forwardFrame)
            return
        }
        view.showFrame(view.sheet.idleFrames[Int((time + stagger) * Timing.idleStepsPerSecond) % view.sheet.idleFrames.count])
    }

    fileprivate func findStandingFrame(of view: OverworldSpriteView, at time: CFTimeInterval, stagger: CFTimeInterval) -> Int {
        guard displayLink != nil || isRecording, !view.sheet.idleFrames.isEmpty else { return view.sheet.forwardFrame }
        return view.sheet.idleFrames[Int((max(elapsed, time) + stagger) * Timing.idleStepsPerSecond) % view.sheet.idleFrames.count]
    }

    fileprivate func findHop(at time: CFTimeInterval, after start: CFTimeInterval) -> CGFloat {
        let progress = (time - start) / Timing.hop
        guard progress > 0, progress < 1, !UIAccessibility.isReduceMotionEnabled else { return 0 }
        return -CGFloat(sin(Double.pi * progress)) * Metrics.hopHeight * layout.pixelScale
    }

    fileprivate func place(_ view: OverworldSpriteView, feet: CGPoint, hop: CGFloat) {
        let size = CGSize(width: view.sheet.frameSizeInPixels.width * layout.pixelScale, height: view.sheet.frameSizeInPixels.height * layout.pixelScale)
        view.frame = CGRect(x: feet.x - size.width / 2, y: feet.y - size.height + hop, width: size.width, height: size.height)
        view.layer.zPosition = feet.y
    }

    fileprivate func popOut(_ view: OverworldSpriteView, progress: CFTimeInterval) {
        guard progress < 1, !UIAccessibility.isReduceMotionEnabled else { return }
        let clamped = CGFloat(max(progress, 0))
        let overshoot: CGFloat = 1.70158
        let eased = 1 + (overshoot + 1) * pow(clamped - 1, 3) + overshoot * pow(clamped - 1, 2)
        let scale = max(Metrics.poppedStartScale + (1 - Metrics.poppedStartScale) * eased, 0.01)
        view.transform = CGAffineTransform(translationX: 0, y: view.bounds.height * (1 - scale) / 2).scaledBy(x: scale, y: scale)
    }

    fileprivate func absorb(_ view: OverworldSpriteView, progress: CFTimeInterval) {
        guard progress >= 0 else { return }
        guard progress < 1 else {
            view.isHidden = true
            return
        }
        let scale = max(1 - CGFloat(progress), 0.01)
        view.transform = CGAffineTransform(scaleX: scale, y: scale)
    }

    fileprivate func placeThrownBall(_ ball: UIImageView, target feet: CGPoint, progress: CFTimeInterval) {
        ball.isHidden = progress < 0 || progress >= 1 || ball.image == nil
        guard !ball.isHidden else { return }
        let scale = layout.pixelScale
        let size = Metrics.ballSize * scale
        let t = CGFloat(progress)
        let start = giftBallFeet.map { CGPoint(x: $0.x, y: $0.y - size / 2) } ?? CGPoint(x: layout.playerFeet.x, y: layout.playerFeet.y - player.bounds.height * 0.6)
        let end = CGPoint(x: feet.x, y: feet.y - shiny.bounds.height * 0.4)
        let center = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t - Metrics.ballArc * scale * 4 * t * (1 - t))
        ball.transform = .identity
        ball.bounds = CGRect(x: 0, y: 0, width: size, height: size)
        ball.center = CGPoint(x: center.x, y: center.y + (ball.layer.anchorPoint.y - 0.5) * size)
        ball.transform = CGAffineTransform(rotationAngle: t * .pi * 2 * Metrics.ballSpins)
        ball.layer.zPosition = max(layout.playerFeet.y, feet.y) + 1
    }

    fileprivate func placeGiftBall(on feet: CGPoint) {
        let size = Metrics.ballSize * layout.pixelScale
        shinyBall.isHidden = shinyBall.image == nil
        shinyBall.transform = .identity
        shinyBall.bounds = CGRect(x: 0, y: 0, width: size, height: size)
        shinyBall.center = CGPoint(x: feet.x, y: feet.y + (shinyBall.layer.anchorPoint.y - 0.5) * size)
        shinyBall.layer.zPosition = giftArt?.giftProp != nil ? giftPropView.layer.zPosition + 1 : feet.y
    }

    fileprivate func findSparkleProgress(at time: CFTimeInterval, triggers: [CFTimeInterval]) -> CGFloat? {
        return triggers.lazy.map { CGFloat((time - $0) / Timing.sparkle) }.first { $0 >= 0 && $0 < 1 }
    }

    // MARK: Evolution moments

    fileprivate func updateMoment(at time: CFTimeInterval) {
        [momentItem, momentSparkle, pokemonHearts, playerHearts].forEach { $0.isHidden = true }
        opponent?.isHidden = true
        guard let active = findActiveMoment(at: time), let pokemon = ([shiny] + stageViews).first(where: { !$0.isHidden }) else { return }
        let progress = active.progress
        switch active.moment {
        case .useItem(let image):
            updateItemUse(image, progress: progress, pokemon: pokemon)
        case .battle(let heldItem):
            updateBattle(progress: progress, pokemon: pokemon, time: time)
            showHeldItem(heldItem, over: pokemon, time: time)
        case .friendship:
            updateFriendship(progress: progress, pokemon: pokemon)
        case .trade(let heldItem):
            updateTrade(progress: progress, pokemon: pokemon)
            if progress > 0.6 {
                showHeldItem(heldItem, over: pokemon, time: time)
            }
        }
    }

    fileprivate func findSlice(of progress: CGFloat, from start: CGFloat, to end: CGFloat) -> CGFloat {
        return min(max((progress - start) / (end - start), 0), 1)
    }

    fileprivate func placeMomentItem(_ image: UIImage?, centeredOn center: CGPoint, sizeFactor: CGFloat = 1) {
        guard let image = image else { return }
        let side = Metrics.momentItemSide * layout.pixelScale * sizeFactor
        momentItem.image = image
        momentItem.isHidden = false
        momentItem.frame = CGRect(x: (center.x - side / 2).rounded(), y: (center.y - side / 2).rounded(), width: side, height: side)
        momentItem.layer.zPosition = player.layer.zPosition + 50
    }

    fileprivate func updateItemUse(_ image: UIImage?, progress: CGFloat, pokemon: OverworldSpriteView) {
        let scale = layout.pixelScale
        let raised = player.sheet.ballRaisingFrames.last
        let hand = raised.flatMap { player.sheet.heldBallCenters[$0] }.map { CGPoint(x: player.frame.minX + $0.x * scale, y: player.frame.minY + $0.y * scale) }
            ?? CGPoint(x: player.frame.midX, y: player.frame.minY)
        let held = hand
        let target = CGPoint(x: pokemon.frame.midX, y: pokemon.frame.midY)
        if progress < 0.5 {
            placeMomentItem(image, centeredOn: held)
            placeSparkle(momentSparkle, over: momentItem, progress: progress >= 0.2 ? findSlice(of: progress, from: 0.2, to: 0.5) : nil)
        } else if progress >= 0.5 && progress < 0.75 {
            let flight = findSlice(of: progress, from: 0.5, to: 0.75)
            let arc = -sin(.pi * flight) * Metrics.itemArc * scale
            placeMomentItem(image, centeredOn: CGPoint(x: held.x + (target.x - held.x) * flight, y: held.y + (target.y - held.y) * flight + arc), sizeFactor: 1 - flight * 0.4)
        } else if progress >= 0.75 {
            placeSparkle(momentSparkle, over: pokemon, progress: findSlice(of: progress, from: 0.75, to: 1))
        }
    }

    fileprivate func updateBattle(progress: CGFloat, pokemon: OverworldSpriteView, time: CFTimeInterval) {
        let scale = layout.pixelScale
        if let opponent = opponent, progress >= 0.05 && progress < 0.8 {
            opponent.isHidden = false
            opponent.transform = .identity
            opponent.alpha = 1
            showIdle(opponent, at: time, stagger: 0.2)
            place(opponent, feet: CGPoint(x: pokemon.frame.midX + Metrics.opponentGap * scale, y: pokemon.frame.maxY), hop: 0)
            popOut(opponent, progress: Double(findSlice(of: progress, from: 0.05, to: 0.17)))
            if progress >= 0.38 && progress < 0.6 {
                opponent.alpha = Int((progress - 0.38) * 40) % 2 == 0 ? 0.25 : 1
            } else if progress >= 0.6 {
                let faint = findSlice(of: progress, from: 0.6, to: 0.8)
                opponent.transform = CGAffineTransform(translationX: 0, y: Metrics.faintDrop * scale * faint)
                opponent.alpha = 1 - faint
            }
        }
        if progress >= 0.25 && progress < 0.5 {
            let charge = findSlice(of: progress, from: 0.25, to: 0.5)
            pokemon.showFrame(pokemon.sheet.stepFrames[Int(charge * 8) % max(pokemon.sheet.stepFrames.count, 1)])
            pokemon.center.x += sin(.pi * charge) * Metrics.chargeDistance * scale
        }
        if progress >= 0.8 {
            placeSparkle(momentSparkle, over: pokemon, progress: findSlice(of: progress, from: 0.8, to: 1))
        }
    }

    fileprivate func showHeldItem(_ image: UIImage?, over pokemon: OverworldSpriteView, time: CFTimeInterval) {
        let bob = sin(CGFloat(time) * .pi * 2) * layout.pixelScale
        placeMomentItem(image, centeredOn: CGPoint(x: pokemon.frame.midX, y: pokemon.frame.minY - Metrics.momentItemSide * layout.pixelScale * 0.4 + bob), sizeFactor: 0.8)
    }

    fileprivate func updateFriendship(progress: CGFloat, pokemon: OverworldSpriteView) {
        let scale = layout.pixelScale
        let hop = abs(sin(findSlice(of: progress, from: 0.1, to: 0.6) * .pi * 2)) * Metrics.hopHeight * scale
        pokemon.center.y -= hop
        for (hearts, target) in [(pokemonHearts, pokemon as UIView), (playerHearts, player as UIView)] {
            let size = CGSize(width: PlaybackHeartsView.sizeInPixels.width * scale, height: PlaybackHeartsView.sizeInPixels.height * scale)
            hearts.isHidden = false
            hearts.frame = CGRect(x: target.frame.midX - size.width / 2, y: target.frame.midY - size.height, width: size.width, height: size.height)
            hearts.layer.zPosition = player.layer.zPosition + 60
            hearts.pixelScale = scale
            hearts.progress = progress * (hearts === playerHearts ? 0.9 : 1)
        }
    }

    fileprivate func updateTrade(progress: CGFloat, pokemon: OverworldSpriteView) {
        let leaving = findSlice(of: progress, from: 0, to: 0.35)
        let returning = findSlice(of: progress, from: 0.55, to: 0.9)
        let size = progress < 0.35 ? 1 - leaving : (progress < 0.55 ? 0 : returning)
        guard size > 0.02 else {
            pokemon.isHidden = true
            placeSparkle(momentSparkle, over: player, progress: progress < 0.55 ? findSlice(of: progress, from: 0.35, to: 0.55) : nil)
            return
        }
        let isSpinning = progress < 0.9
        let turns = Int((progress < 0.35 ? leaving : returning) * 10)
        if isSpinning {
            pokemon.showFrame(turns % 2 == 0 ? pokemon.sheet.forwardFrame : pokemon.sheet.stepFrames.first ?? pokemon.sheet.forwardFrame)
        }
        let flip: CGFloat = isSpinning && turns % 4 >= 2 ? -1 : 1
        pokemon.transform = CGAffineTransform(translationX: 0, y: pokemon.bounds.height * (1 - size) / 2).scaledBy(x: size * flip, y: size)
    }

    fileprivate func placeBurst(over target: UIView, progress: CFTimeInterval) {
        shinyBurst.isHidden = progress < 0 || progress >= 1 || target.isHidden
        guard !shinyBurst.isHidden else { return }
        let size = PlaybackShinyBurstView.sizeInPixels * layout.pixelScale
        shinyBurst.frame = CGRect(x: target.frame.midX - size / 2, y: target.frame.midY - size / 2, width: size, height: size)
        shinyBurst.layer.zPosition = target.layer.zPosition + 1
        shinyBurst.pixelScale = layout.pixelScale
        shinyBurst.progress = CGFloat(progress)
    }

    fileprivate func placeSparkle(_ sparkle: PlaybackSparkleView, over target: UIView, progress: CGFloat?) {
        sparkle.isHidden = progress == nil || target.isHidden
        guard let progress = progress, !sparkle.isHidden else { return }
        let size = PlaybackSparkleView.sizeInPixels * layout.pixelScale
        sparkle.frame = CGRect(x: target.frame.midX - size / 2, y: target.frame.midY - size / 2, width: size, height: size)
        sparkle.layer.zPosition = target.layer.zPosition + 1
        sparkle.pixelScale = layout.pixelScale
        sparkle.progress = progress
    }
}
