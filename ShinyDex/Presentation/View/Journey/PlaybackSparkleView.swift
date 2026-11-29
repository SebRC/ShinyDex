import UIKit

final class PlaybackSparkleView: UIView {
    static let sizeInPixels: CGFloat = 48
    fileprivate static let starCount = 6
    fileprivate static let angleOffset: CGFloat = 20
    fileprivate static let spin: CGFloat = 30
    fileprivate static let innerRadius: CGFloat = 6
    fileprivate static let outerRadius: CGFloat = 19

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
        let eased = 1 - (1 - progress) * (1 - progress)
        let radius = (PlaybackSparkleView.innerRadius + (PlaybackSparkleView.outerRadius - PlaybackSparkleView.innerRadius) * eased) * pixelScale
        let arm = max((sin(.pi * progress) * PixelStar.largestArm).rounded(), 1)
        for index in 0..<PlaybackSparkleView.starCount {
            let degrees = PlaybackSparkleView.angleOffset + CGFloat(index) * 360 / CGFloat(PlaybackSparkleView.starCount) + PlaybackSparkleView.spin * eased
            let angle = degrees * .pi / 180
            let point = PixelStar.snap(CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius), to: pixel)
            PixelStar.draw(at: point, arm: index.isMultiple(of: 2) ? arm : max(arm - 1, 1), pixel: pixel, in: context)
        }
    }
}
