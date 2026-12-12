import UIKit

final class SaveFileProgressCell: UITableViewCell {
    static let reuseIdentifier = "saveFileProgressCell"
    static let tilesPerRow = 2

    fileprivate let rows = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        rows.axis = .vertical
        rows.spacing = Spacing.small
        contentView.addAutoLayoutSubviews(rows)
        rows.pinEdges(to: contentView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(progress: SaveFileProgress, onOpen: @escaping (MilestoneSection) -> Void) {
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let badges = progress.sections.first { $0.kind == .badges && $0.items.allSatisfy { $0.imageName != nil } }
        if let badges = badges {
            let badgeCase = BadgeCaseView(section: badges)
            badgeCase.onTap = { onOpen(.badges) }
            rows.addArrangedSubview(badgeCase)
        }
        var tiles = progress.sections.filter { $0.kind != badges?.kind }.map { section in makeTile(for: section, onOpen: onOpen) }
        if !progress.stars.isEmpty {
            tiles.append(makeStarsTile(for: progress, onOpen: onOpen))
        }
        stride(from: 0, to: tiles.count, by: SaveFileProgressCell.tilesPerRow).forEach { start in
            let rowTiles = Array(tiles[start..<min(start + SaveFileProgressCell.tilesPerRow, tiles.count)])
            let row = UIStackView(arrangedSubviews: rowTiles + makeSpacers(count: SaveFileProgressCell.tilesPerRow - rowTiles.count))
            row.spacing = Spacing.small
            row.distribution = .fillEqually
            row.alignment = .fill
            rows.addArrangedSubview(row)
        }
    }

    fileprivate func makeTile(for section: SaveFileProgress.Section, onOpen: @escaping (MilestoneSection) -> Void) -> StatTile {
        let tile = StatTile(caption: section.kind.title)
        tile.onTap = { onOpen(section.kind) }
        tile.setValue(section.countText, spokenValue: SaveFileProgress.formatCount(section.completedCount, of: section.items.count),
                      isEmphasized: section.nextItem == nil)
        if let next = section.nextItem {
            tile.setDetail("Next: \(next.title)")
        }
        else {
            tile.setDetail("Complete", isEmphasized: true)
        }
        return tile
    }

    fileprivate func makeStarsTile(for progress: SaveFileProgress, onOpen: @escaping (MilestoneSection) -> Void) -> StatTile {
        let tile = StatTile(caption: MilestoneSection.trainerCard.title)
        tile.onTap = { onOpen(.trainerCard) }
        tile.setValue(progress.starsText, spokenValue: progress.spokenStars, isEmphasized: progress.earnedStars > 0)
        tile.setDetail(progress.spokenStars)
        return tile
    }

    fileprivate func makeSpacers(count: Int) -> [UIView] {
        return (0..<max(count, 0)).map { _ in UIView() }
    }
}

fileprivate final class BadgeCaseView: UIControl {
    static let badgesPerRow = 8

    var onTap: (() -> Void)?

    init(section: SaveFileProgress.Section) {
        super.init(frame: .zero)
        backgroundColor = Color.surface
        layer.cornerRadius = CornerRadius.standard
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = section.kind.title
        accessibilityValue = [SaveFileProgress.formatCount(section.completedCount, of: section.items.count),
                              section.nextItem.map { "next: \($0.title)" }].compactMap { $0 }.joined(separator: ", ")

        let captionLabel = UILabel(style: .caption1, weight: .semibold, color: Color.textTertiary)
        captionLabel.text = section.kind.title.uppercased()
        let countLabel = UILabel(style: .caption1, weight: .semibold, color: section.nextItem == nil ? Color.accent : Color.textSecondary)
        countLabel.font = UIFont.make(.caption1, weight: .semibold, monospacedDigits: true)
        countLabel.text = section.countText
        let chevron = UIImageView(image: UIImage.makeSymbol("chevron.right", pointSize: 12, weight: .semibold))
        chevron.tintColor = Color.textQuaternary
        let header = UIStackView(arrangedSubviews: [captionLabel, UIView(), countLabel, chevron])
        header.spacing = Spacing.small
        header.alignment = .center

        let stack = UIStackView(arrangedSubviews: [header, BadgeCaseView.makeGrid(of: section.items)])
        stack.axis = .vertical
        stack.spacing = Spacing.medium
        stack.isUserInteractionEnabled = false
        addAutoLayoutSubviews(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: Spacing.medium, left: 14, bottom: Spacing.medium, right: 14))
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet {
            backgroundColor = isHighlighted ? Color.surfaceRaised : Color.surface
        }
    }

    fileprivate static func makeGrid(of items: [SaveFileProgress.Item]) -> UIStackView {
        let grid = UIStackView(arrangedSubviews: stride(from: 0, to: items.count, by: badgesPerRow).map { start in
            makeRow(of: Array(items[start..<min(start + badgesPerRow, items.count)]))
        })
        grid.axis = .vertical
        grid.spacing = Spacing.small
        return grid
    }

    fileprivate static func makeRow(of items: [SaveFileProgress.Item]) -> UIStackView {
        let badgeViews: [UIView] = items.map { item in
            let imageView = UIImageView(image: item.makeBadgeImage())
            imageView.contentMode = .scaleAspectFit
            imageView.heightAnchor.constraint(equalTo: imageView.widthAnchor).isActive = true
            return imageView
        }
        let spacers = (0..<(badgesPerRow - items.count)).map { _ in UIView() }
        let row = UIStackView(arrangedSubviews: badgeViews + spacers)
        row.spacing = Spacing.small
        row.distribution = .fillEqually
        return row
    }

    @objc fileprivate func tapped() {
        onTap?()
    }
}
