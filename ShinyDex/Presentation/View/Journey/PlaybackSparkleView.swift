import UIKit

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
