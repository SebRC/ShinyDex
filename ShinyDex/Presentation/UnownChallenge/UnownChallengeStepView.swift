import UIKit

final class UnownChallengeStepView: UIView {
    struct Button {
        let title: String
        let style: ButtonStyle
        let onTap: () -> Void
    }

    struct Content {
        let image: UIImage?
        let title: String
        let subtitle: String
        var isDone = false
        var isLocked = false
        var buttons = [Button]()
        var menu: UIMenu? = nil
        var onTap: (() -> Void)? = nil
    }

    fileprivate static let spriteSide: CGFloat = 72
    fileprivate static let menuSide: CGFloat = 44

    fileprivate let card = UIView()
    fileprivate let summary = UIControl()
    fileprivate let sprite = UIImageView()
    fileprivate let titleLabel = UILabel(style: .title3, weight: .semibold, lines: 0)
    fileprivate let subtitleLabel = UILabel(style: .subheadline, color: Color.textTertiary, lines: 0)
    fileprivate let checkmark = UIImageView(image: UIImage.makeSymbol("checkmark.circle.fill", pointSize: 22, weight: .semibold))
    fileprivate let menuButton = UIButton.makeSymbolButton("ellipsis.circle", pointSize: 20, accessibilityLabel: "More")
    fileprivate let buttonStack = UIStackView()
    fileprivate var onTap: (() -> Void)?

    init(title: String) {
        super.init(frame: .zero)
        let header = SectionHeaderLabel(text: title)
        card.backgroundColor = Color.surface
        card.layer.cornerRadius = CornerRadius.standard
        sprite.contentMode = .scaleAspectFit
        sprite.layer.magnificationFilter = .nearest
        checkmark.tintColor = Color.success
        checkmark.setContentHuggingPriority(.required, for: .horizontal)
        menuButton.tintColor = Color.accent
        menuButton.showsMenuAsPrimaryAction = true
        buttonStack.axis = .vertical
        buttonStack.spacing = Spacing.small

        let labels = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        labels.axis = .vertical
        labels.spacing = 2
        let summaryRow = UIStackView(arrangedSubviews: [sprite, labels, checkmark])
        summaryRow.alignment = .center
        summaryRow.spacing = Spacing.medium
        summaryRow.isUserInteractionEnabled = false
        summary.addAutoLayoutSubviews(summaryRow)
        summaryRow.pinEdges(to: summary)
        summary.isAccessibilityElement = true
        summary.addTarget(self, action: #selector(summaryTapped), for: .touchUpInside)

        let topRow = UIStackView(arrangedSubviews: [summary, menuButton])
        topRow.alignment = .center
        topRow.spacing = Spacing.extraSmall
        let content = UIStackView(arrangedSubviews: [topRow, buttonStack])
        content.axis = .vertical
        content.spacing = Spacing.medium
        card.addAutoLayoutSubviews(content)
        content.pinEdges(to: card, insets: UIEdgeInsets(top: Spacing.medium, left: Spacing.medium, bottom: Spacing.medium, right: Spacing.medium))

        let stack = UIStackView(arrangedSubviews: [header, card])
        stack.axis = .vertical
        stack.spacing = Spacing.small
        addAutoLayoutSubviews(stack)
        stack.pinEdges(to: self)
        NSLayoutConstraint.activate([
            sprite.widthAnchor.constraint(equalToConstant: UnownChallengeStepView.spriteSide),
            sprite.heightAnchor.constraint(equalToConstant: UnownChallengeStepView.spriteSide),
            menuButton.widthAnchor.constraint(equalToConstant: UnownChallengeStepView.menuSide),
            menuButton.heightAnchor.constraint(equalToConstant: UnownChallengeStepView.menuSide)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ content: Content) {
        sprite.image = content.image
        sprite.isHidden = content.image == nil
        titleLabel.text = content.title
        subtitleLabel.text = content.subtitle
        titleLabel.textColor = content.isLocked ? Color.textQuaternary : Color.textPrimary
        subtitleLabel.textColor = content.isLocked ? Color.textQuaternary : Color.textTertiary
        checkmark.isHidden = !content.isDone
        menuButton.menu = content.menu
        menuButton.isHidden = content.menu == nil
        onTap = content.onTap
        summary.isEnabled = content.onTap != nil
        summary.accessibilityLabel = [content.title, content.subtitle, content.isDone ? "Done" : nil].compactMap { $0 }.joined(separator: ", ")
        summary.accessibilityTraits = content.onTap == nil ? .staticText : .button

        buttonStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        buttonStack.isHidden = content.buttons.isEmpty
        for item in content.buttons {
            let button = UIButton.make(item.style, title: item.title)
            button.addAction(UIAction { _ in item.onTap() }, for: .touchUpInside)
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: UnownChallengeStepView.menuSide).isActive = true
            buttonStack.addArrangedSubview(button)
        }
    }

    @objc fileprivate func summaryTapped() {
        onTap?()
    }
}
