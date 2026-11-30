import UIKit

final class PlaybackHeartsView: UIView {
    static let sizeInPixels = CGSize(width: 32, height: 40)
    fileprivate static let shape = [
        ".XX.XX.",
        "XOOXXXX",
        "XOXXXXX",
        "XXXXXXX",
        ".XXXXX.",
        "..XXX..",
        "...X..."
    ]
    fileprivate static let starts: [CGFloat] = [0, 0.22, 0.44]
    fileprivate static let horizontalOffsets: [CGFloat] = [-8, 6, -2]
    fileprivate static let riseDuration: CGFloat = 0.55
    fileprivate static let sway: CGFloat = 3
    fileprivate static let fillColor = Color.Danger400
    fileprivate static let shineColor = Color.Grey100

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
        let shapeWidth = CGFloat(PlaybackHeartsView.shape[0].count)
        for (index, start) in PlaybackHeartsView.starts.enumerated() {
            let local = (progress - start) / PlaybackHeartsView.riseDuration
            guard local >= 0 && local < 1 else { continue }
            let rise = (1 - (1 - local) * (1 - local)) * (bounds.height - shapeWidth * pixel)
            let sway = sin(local * .pi * 2) * PlaybackHeartsView.sway * pixel
            let originX = ((bounds.midX + PlaybackHeartsView.horizontalOffsets[index] * pixel + sway - shapeWidth * pixel / 2) / pixel).rounded() * pixel
            let originY = ((bounds.maxY - shapeWidth * pixel - rise) / pixel).rounded() * pixel
            let alpha = local < 0.75 ? 1 : (1 - local) / 0.25
            for (row, line) in PlaybackHeartsView.shape.enumerated() {
                for (column, mark) in line.enumerated() where mark != "." {
                    (mark == "O" ? PlaybackHeartsView.shineColor : PlaybackHeartsView.fillColor).withAlphaComponent(alpha).setFill()
                    context.fill(CGRect(x: originX + CGFloat(column) * pixel, y: originY + CGFloat(row) * pixel, width: pixel, height: pixel))
                }
            }
        }
    }
}
