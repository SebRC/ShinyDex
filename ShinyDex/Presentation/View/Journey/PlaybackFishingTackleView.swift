import UIKit

final class PlaybackFishingTackleView: UIView {
    struct Splash {
        let center: CGPoint
        let progress: CGFloat
    }

    fileprivate static let rodColor = Color.Orange800
    fileprivate static let rodTipColor = Color.Orange600
    fileprivate static let lineColor = Color.Grey200
    fileprivate static let floatTopColor = Color.Danger500
    fileprivate static let floatBottomColor = Color.Grey100
    fileprivate static let floatOutlineColor = Color.Grey900
    fileprivate static let splashColor = Color.Grey100
    fileprivate static let splashShadeColor = Color.Info200
    fileprivate static let largestSplashRadius: CGFloat = 9
    fileprivate static let splashDrops = 8

    var pixelScale: CGFloat = 1
    var rod: (hand: CGPoint, tip: CGPoint)?
    var lineStart: CGPoint?
    var lineEnd: CGPoint?
    var showsFloat = false
    var splashes = [Splash]()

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
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let pixel = max(pixelScale.rounded(), 1)
        for splash in splashes {
            drawSplash(splash, pixel: pixel, in: context)
        }
        if let rod = rod {
            drawLine(from: rod.hand, to: rod.tip, color: PlaybackFishingTackleView.rodColor, pixel: pixel, in: context)
            PlaybackFishingTackleView.rodTipColor.setFill()
            context.fill(CGRect(origin: PixelStar.snap(rod.tip, to: pixel), size: CGSize(width: pixel, height: pixel)))
        }
        if let lineStart = lineStart, let lineEnd = lineEnd {
            drawLine(from: lineStart, to: lineEnd, color: PlaybackFishingTackleView.lineColor, pixel: pixel, in: context)
            if showsFloat {
                drawFloat(at: lineEnd, pixel: pixel, in: context)
            }
        }
    }

    fileprivate func drawLine(from start: CGPoint, to end: CGPoint, color: UIColor, pixel: CGFloat, in context: CGContext) {
        color.setFill()
        let steps = max(Int(max(abs(end.x - start.x), abs(end.y - start.y)) / pixel), 1)
        for step in 0...steps {
            let progress = CGFloat(step) / CGFloat(steps)
            let point = PixelStar.snap(CGPoint(x: start.x + (end.x - start.x) * progress, y: start.y + (end.y - start.y) * progress), to: pixel)
            context.fill(CGRect(origin: point, size: CGSize(width: pixel, height: pixel)))
        }
    }

    fileprivate func drawFloat(at point: CGPoint, pixel: CGFloat, in context: CGContext) {
        let origin = PixelStar.snap(point, to: pixel)
        PlaybackFishingTackleView.floatOutlineColor.setFill()
        context.fill(CGRect(x: origin.x - pixel * 2, y: origin.y - pixel * 2, width: pixel * 5, height: pixel * 5))
        PlaybackFishingTackleView.floatTopColor.setFill()
        context.fill(CGRect(x: origin.x - pixel, y: origin.y - pixel, width: pixel * 3, height: pixel * 2))
        PlaybackFishingTackleView.floatBottomColor.setFill()
        context.fill(CGRect(x: origin.x - pixel, y: origin.y + pixel, width: pixel * 3, height: pixel))
    }

    fileprivate func drawSplash(_ splash: Splash, pixel: CGFloat, in context: CGContext) {
        guard splash.progress >= 0, splash.progress < 1 else { return }
        let eased = 1 - (1 - splash.progress) * (1 - splash.progress)
        let radius = (2 + (PlaybackFishingTackleView.largestSplashRadius - 2) * eased) * pixelScale
        let rise = sin(.pi * splash.progress) * 5 * pixelScale
        let size = splash.progress < 0.6 ? pixel * 2 : pixel
        for index in 0..<PlaybackFishingTackleView.splashDrops {
            let angle = CGFloat(index) / CGFloat(PlaybackFishingTackleView.splashDrops) * 2 * .pi
            let lift = index.isMultiple(of: 2) ? rise : rise / 2
            let point = PixelStar.snap(CGPoint(x: splash.center.x + cos(angle) * radius, y: splash.center.y + sin(angle) * radius * 0.4 - lift), to: pixel)
            (index.isMultiple(of: 2) ? PlaybackFishingTackleView.splashColor : PlaybackFishingTackleView.splashShadeColor).setFill()
            context.fill(CGRect(origin: point, size: CGSize(width: size, height: size)))
        }
    }
}
