import UIKit

final class PlaybackShinyBurstView: UIView {
    static let sizeInPixels: CGFloat = 76

    fileprivate struct Wave {
        let start: CGFloat
        let end: CGFloat
        let starCount: Int
        let angleOffset: CGFloat
        let spin: CGFloat
        let fromRadius: CGFloat
        let toRadius: CGFloat
    }

    fileprivate static let waves = [
        Wave(start: 0.08, end: 0.62, starCount: 8, angleOffset: 0, spin: 50, fromRadius: 5, toRadius: 30),
        Wave(start: 0.38, end: 1, starCount: 6, angleOffset: 30, spin: -70, fromRadius: 32, toRadius: 6)
    ]
    fileprivate static let glintEnd: CGFloat = 0.3
    fileprivate static let longestGlintArm: CGFloat = 9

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
        let center = PixelStar.snap(CGPoint(x: bounds.midX, y: bounds.midY), to: pixel)
        drawGlint(at: center, pixel: pixel, in: context)
        for wave in PlaybackShinyBurstView.waves {
            drawStars(of: wave, around: center, pixel: pixel, in: context)
        }
    }

    fileprivate func drawGlint(at center: CGPoint, pixel: CGFloat, in context: CGContext) {
        guard progress < PlaybackShinyBurstView.glintEnd else { return }
        let local = progress / PlaybackShinyBurstView.glintEnd
        let arm = (sin(.pi * local) * PlaybackShinyBurstView.longestGlintArm).rounded()
        guard arm > 0 else { return }
        PixelStar.draw(at: center, arm: arm, pixel: pixel, in: context)
    }

    fileprivate func drawStars(of wave: Wave, around center: CGPoint, pixel: CGFloat, in context: CGContext) {
        guard progress >= wave.start && progress < wave.end else { return }
        let local = (progress - wave.start) / (wave.end - wave.start)
        let eased = 1 - (1 - local) * (1 - local)
        let radius = (wave.fromRadius + (wave.toRadius - wave.fromRadius) * eased) * pixelScale
        let arm = max((sin(.pi * local) * PixelStar.largestArm).rounded(), 1)
        for index in 0..<wave.starCount {
            let degrees = wave.angleOffset + CGFloat(index) * 360 / CGFloat(wave.starCount) + wave.spin * eased
            let angle = degrees * .pi / 180
            let point = PixelStar.snap(CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius), to: pixel)
            PixelStar.draw(at: point, arm: index.isMultiple(of: 2) ? arm : max(arm - 1, 1), pixel: pixel, in: context)
        }
    }
}
