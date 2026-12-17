import UIKit

enum MenuCard {
    struct Row {
        let title: String
        let value: String
        let menu: UIMenu
        var primaryAction: UIAction? = nil
    }

    static func make(rows: [Row]) -> UIView {
        let content = makeStack(rows: rows)
        let card = UIView()
        card.backgroundColor = Color.surface
        card.layer.cornerRadius = CornerRadius.standard
        card.layer.cornerCurve = .continuous
        card.addAutoLayoutSubviews(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: Spacing.small),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: Spacing.large),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -Spacing.small),
            content.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -Spacing.small)
        ])
        return card
    }

    static func makeStack(rows: [Row]) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: rows.map(makeRow))
        stack.axis = .vertical
        stack.spacing = Spacing.small
        return stack
    }

    static func makeAction(title: String, subtitle: String?, isSelected: Bool, handler: @escaping () -> Void) -> UIAction {
        return UIAction(title: title, subtitle: subtitle, state: isSelected ? .on : .off) { _ in handler() }
    }

    fileprivate static func makeRow(_ row: Row) -> UIView {
        let label = UILabel(style: .body, weight: .regular, color: Color.textPrimary)
        label.text = row.title
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        var configuration = UIButton.Configuration.plain()
        configuration.baseForegroundColor = Color.accent
        configuration.image = UIImage(systemName: "chevron.up.chevron.down")
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(font: UIFont.make(.footnote, weight: .semibold))
        configuration.imagePlacement = .trailing
        configuration.imagePadding = Spacing.extraSmall
        configuration.titleLineBreakMode = .byTruncatingTail
        var attributedTitle = AttributedString(row.value)
        attributedTitle.font = UIFont.make(.body, weight: .regular)
        configuration.attributedTitle = attributedTitle
        let button = UIButton(configuration: configuration)
        if let primaryAction = row.primaryAction {
            button.addAction(primaryAction, for: .primaryActionTriggered)
        }
        else {
            button.menu = row.menu
            button.showsMenuAsPrimaryAction = true
        }
        button.contentHorizontalAlignment = .trailing
        button.accessibilityLabel = row.title
        button.accessibilityValue = row.value
        let stack = UIStackView(arrangedSubviews: [label, button])
        stack.spacing = Spacing.medium
        stack.alignment = .center
        return stack
    }
}

extension EncounterArea {
    var title: String {
        return [area, condition].compactMap { $0 }.joined(separator: " · ")
    }

    var timeTitle: String {
        return condition ?? "Any Time"
    }
}

extension EncounterArea.Technique {
    var title: String {
        switch self {
        case .repel: return "Repel Trick"
        case .repelWithPressure: return "Repel Trick with Pressure"
        case .keenEye: return "Keen Eye"
        case .staticAbility: return "Static"
        case .magnetPull: return "Magnet Pull"
        }
    }

    var explanation: String {
        switch self {
        case .repel: return "Lead with a Pokémon at the level shown and use a Repel, so weaker Pokémon don't appear."
        case .repelWithPressure: return "A Pressure, Hustle or Vital Spirit lead at the level shown makes wild Pokémon appear at higher levels, so more of them get past the Repel."
        case .keenEye: return "A Keen Eye or Intimidate lead at the level shown halves encounters with Pokémon 5 or more levels below it."
        case .staticAbility: return "A lead with Static makes Electric types appear more often."
        case .magnetPull: return "A lead with Magnet Pull makes Steel types appear more often."
        }
    }
}

extension EncounterArea.TechniqueOption {
    var subtitle: String {
        return [leadLevel.map { "Lv. \($0) lead" }, "\(ratePercent)%"].compactMap { $0 }.joined(separator: " · ")
    }
}
