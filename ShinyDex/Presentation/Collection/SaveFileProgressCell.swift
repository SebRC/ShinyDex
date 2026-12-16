import UIKit

final class SaveFileProgressCell: UITableViewCell {
    static let reuseIdentifier = "saveFileProgressCell"

    fileprivate let starsTile = StatTile(caption: "Stars")

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        contentView.addAutoLayoutSubviews(starsTile)
        starsTile.pinEdges(to: contentView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(progress: SaveFileProgress, onOpen: @escaping () -> Void) {
        starsTile.onTap = onOpen
        starsTile.setValue(progress.starsText, spokenValue: progress.spokenStars, isEmphasized: progress.earnedStars > 0)
        if let next = progress.nextStar {
            starsTile.setDetail("Next: \(next.title)")
        }
        else {
            starsTile.setDetail("Complete", isEmphasized: true)
        }
    }
}
