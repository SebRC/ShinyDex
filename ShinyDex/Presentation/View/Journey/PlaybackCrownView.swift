import UIKit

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
