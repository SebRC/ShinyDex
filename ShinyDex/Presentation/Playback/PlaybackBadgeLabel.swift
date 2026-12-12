import UIKit

final class PlaybackBadgeLabel: UILabel {
    fileprivate static let insets = UIEdgeInsets(top: Spacing.extraSmall, left: Spacing.medium, bottom: Spacing.extraSmall, right: Spacing.medium)

    init(text: String, isHighlighted: Bool) {
        super.init(frame: .zero)
        self.text = text
        font = UIFont.make(.footnote, weight: .bold)
        adjustsFontForContentSizeCategory = true
        textAlignment = .center
        textColor = isHighlighted ? Color.accent : Color.textSecondary
        backgroundColor = isHighlighted ? Color.accentSubtle : Color.surfaceRaised
        layer.masksToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: PlaybackBadgeLabel.insets))
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let insets = PlaybackBadgeLabel.insets
        let fitting = super.sizeThatFits(CGSize(width: size.width - insets.left - insets.right, height: size.height))
        return CGSize(width: min(fitting.width + insets.left + insets.right, size.width), height: fitting.height + insets.top + insets.bottom)
    }

    override var intrinsicContentSize: CGSize {
        let insets = PlaybackBadgeLabel.insets
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = CornerRadius.capsule(height: bounds.height)
    }
}
