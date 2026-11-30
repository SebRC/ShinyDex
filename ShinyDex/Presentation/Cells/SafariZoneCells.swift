import UIKit

final class SafariEncounterCell: UITableViewCell {
    static let reuseIdentifier = "safariEncounterCell"
    fileprivate static let spriteSide: CGFloat = 56
    fileprivate static let lockedAlpha: CGFloat = 0.35

    fileprivate let spriteImageView = UIImageView()
    fileprivate let nameLabel = UILabel(style: .body, weight: .semibold)
    fileprivate let detailLabel = UILabel(style: .footnote, color: Color.textTertiary, lines: 0)
    fileprivate let bonusLabel = PlaybackBadgeLabel(text: "Bonus", isHighlighted: true)
    fileprivate let valueLabel = UILabel(style: .title3, weight: .bold)
    fileprivate let lockView = UIImageView(image: UIImage.makeSymbol("lock.fill", pointSize: 15, weight: .semibold))

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Color.surface
        selectionStyle = .none
        spriteImageView.contentMode = .scaleAspectFit
        spriteImageView.layer.magnificationFilter = .nearest
        valueLabel.font = UIFont.make(.title3, weight: .bold, monospacedDigits: true)
        lockView.tintColor = Color.textTertiary
        lockView.contentMode = .center
        bonusLabel.font = UIFont.make(.caption2, weight: .bold)
        [bonusLabel, valueLabel, lockView].forEach {
            $0.setContentHuggingPriority(.required, for: .horizontal)
            $0.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        let nameRow = UIStackView(arrangedSubviews: [nameLabel, bonusLabel])
        nameRow.spacing = Spacing.small
        nameRow.alignment = .center
        let labels = UIStackView(arrangedSubviews: [nameRow, detailLabel])
        labels.axis = .vertical
        labels.alignment = .leading
        labels.spacing = 2
        let row = UIStackView(arrangedSubviews: [spriteImageView, labels, UIView(), valueLabel, lockView])
        row.alignment = .center
        row.spacing = Spacing.medium
        contentView.addAutoLayoutSubviews(row)
        row.pinEdges(to: contentView, insets: UIEdgeInsets(top: Spacing.extraSmall, left: Spacing.small, bottom: Spacing.extraSmall, right: Spacing.large))
        NSLayoutConstraint.activate([
            spriteImageView.widthAnchor.constraint(equalToConstant: SafariEncounterCell.spriteSide),
            spriteImageView.heightAnchor.constraint(equalToConstant: SafariEncounterCell.spriteSide)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(encounter: SafariEncounterRow) {
        spriteImageView.image = PokemonSprites.makeImage(pokemonName: encounter.name)
        spriteImageView.alpha = encounter.isBlocked ? SafariEncounterCell.lockedAlpha : 1
        nameLabel.text = encounter.name
        nameLabel.textColor = encounter.isBlocked ? Color.textSecondary : Color.textPrimary
        let detail = NSMutableAttributedString(string: encounter.levelText, attributes: [.foregroundColor: Color.textTertiary])
        if let change = encounter.changeText {
            let color = encounter.percent > encounter.basePercent ? Color.accent : Color.textTertiary
            detail.append(NSAttributedString(string: "\n\(change)", attributes: [.foregroundColor: color]))
        }
        detailLabel.attributedText = detail
        bonusLabel.isHidden = !encounter.isBonus
        valueLabel.text = encounter.percentText
        valueLabel.textColor = encounter.isBlocked ? Color.textTertiary : Color.textPrimary
        valueLabel.isHidden = false
        lockView.isHidden = true
        accessibilityLabel = [encounter.name, encounter.isBonus ? "bonus" : nil, encounter.levelText, encounter.isBlocked ? nil : "\(encounter.percentText)", encounter.changeText]
            .compactMap { $0 }.joined(separator: ", ")
    }

    func configure(locked: SafariLockedBonus) {
        spriteImageView.image = PokemonSprites.makeImage(pokemonName: locked.name)
        spriteImageView.alpha = SafariEncounterCell.lockedAlpha
        nameLabel.text = locked.name
        nameLabel.textColor = Color.textSecondary
        detailLabel.attributedText = nil
        detailLabel.text = locked.requirementText
        detailLabel.textColor = Color.textTertiary
        bonusLabel.isHidden = true
        valueLabel.isHidden = true
        lockView.isHidden = false
        accessibilityLabel = "\(locked.name), locked, \(locked.requirementText.replacingOccurrences(of: "\n", with: ", "))"
    }
}

final class SafariLayoutCell: UITableViewCell {
    static let reuseIdentifier = "safariLayoutCell"
    fileprivate static let columns = 3

    fileprivate let grid = UIStackView()
    var onSelect: ((Int) -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        grid.axis = .vertical
        grid.spacing = Spacing.small
        contentView.addAutoLayoutSubviews(grid)
        grid.pinEdges(to: contentView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(slots: [SafariSlotSummary]) {
        grid.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for rowStart in stride(from: 0, to: slots.count, by: SafariLayoutCell.columns) {
            let row = UIStackView()
            row.spacing = Spacing.small
            row.distribution = .fillEqually
            for slot in slots[rowStart..<min(rowStart + SafariLayoutCell.columns, slots.count)] {
                let tile = SafariAreaTile(slot: slot)
                tile.addTarget(self, action: #selector(tilePressed(_:)), for: .touchUpInside)
                row.addArrangedSubview(tile)
            }
            grid.addArrangedSubview(row)
        }
    }

    @objc fileprivate func tilePressed(_ sender: SafariAreaTile) {
        onSelect?(sender.slot)
    }
}

final class SafariAreaTile: UIControl {
    let slot: Int
    fileprivate let titleLabel = UILabel(style: .subheadline, weight: .bold)
    fileprivate let detailLabel = UILabel(style: .caption1, color: Color.textTertiary, lines: 2)

    init(slot summary: SafariSlotSummary) {
        slot = summary.slot
        super.init(frame: .zero)
        backgroundColor = Color.surface
        layer.cornerRadius = CornerRadius.standard
        titleLabel.text = summary.area.title
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.8
        let objectCount = summary.objectCounts.values.reduce(0, +)
        let objects = objectCount == 0 ? "No objects" : (objectCount == 1 ? "1 object" : "\(objectCount) objects")
        let days = summary.days == 1 ? "1 day" : "\(summary.days) days"
        detailLabel.text = "\(objects)\n\(days)"
        let bonusCount = summary.encounters.filter { $0.isBonus }.count
        let bonusLabel = UILabel(style: .caption2, weight: .bold, color: Color.accent)
        bonusLabel.text = bonusCount == 0 ? " " : (bonusCount == 1 ? "1 bonus" : "\(bonusCount) bonus")
        let stack = UIStackView(arrangedSubviews: [titleLabel, detailLabel, bonusLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.isUserInteractionEnabled = false
        addAutoLayoutSubviews(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: Spacing.small, left: Spacing.small, bottom: Spacing.small, right: Spacing.small))
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = [summary.area.title, objects, days, bonusCount == 0 ? nil : bonusLabel.text].compactMap { $0 }.joined(separator: ", ")
        accessibilityHint = "Opens the area's setup."
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet {
            backgroundColor = isHighlighted ? Color.surfaceRaised : Color.surface
        }
    }
}
