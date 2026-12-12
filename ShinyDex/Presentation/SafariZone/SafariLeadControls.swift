import UIKit

final class SafariLeadControls {
    let levelCell = CatchRateStepperCell(title: "Lead level", subtitle: "Repel compares against this level", range: SafariLead.levelRange)
    let abilityCell = SafariAbilityCell()
    let repelCell = CatchRateSwitchCell(title: "Repel", subtitle: "Blocks wild Pokémon below the lead's level")

    var cells: [UITableViewCell] {
        return [levelCell, abilityCell, repelCell]
    }

    init(presenter: UIViewController, onChange: @escaping (UpdateSafariZoneCommand.Change) -> Void) {
        levelCell.subtitleLabel.numberOfLines = 0
        repelCell.subtitleLabel.numberOfLines = 0
        levelCell.onChange = { onChange(.leadLevel($0)) }
        levelCell.onValueTapped = { [weak presenter, weak levelCell] in
            guard let levelCell = levelCell else { return }
            let range = levelCell.range
            presenter?.presentTextInput(title: "Lead level", message: "Enter a level from \(range.lowerBound) to \(range.upperBound).", text: "\(levelCell.value)",
                                        placeholder: "\(levelCell.value)", keyboardType: .numberPad,
                                        isValid: { Int($0).map { range.contains($0) } ?? false }) { value in
                Int(value).map { onChange(.leadLevel($0)) }
            }
        }
        abilityCell.onChange = { onChange(.leadAbility($0)) }
        repelCell.onChange = { onChange(.repel($0)) }
    }

    func update(lead: SafariLead, method: SafariEncounterMethod) {
        levelCell.update(value: lead.level)
        abilityCell.update(ability: lead.ability)
        repelCell.toggle.isOn = lead.usesRepel
        repelCell.subtitleLabel.text = method == .walking || method == .surfing ? "Blocks wild Pokémon below the lead's level" : "Doesn't work when fishing"
    }
}

final class SafariAbilityCell: CatchRateControlCell {
    fileprivate let button = UIButton.make(.tinted, title: SafariLeadAbility.none.shortTitle, typeStyle: .subheadline, cornerRadius: CornerRadius.small)
    var onChange: ((SafariLeadAbility) -> Void)?

    override init() {
        super.init()
        titleLabel.text = "Lead ability"
        subtitleLabel.numberOfLines = 0
        button.showsMenuAsPrimaryAction = true
        button.accessibilityLabel = "Lead ability"
        layOut([button], subtitle: " ")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(ability: SafariLeadAbility) {
        button.setStyledTitle(ability.shortTitle, typeStyle: .subheadline)
        button.accessibilityValue = ability.title
        subtitleLabel.text = ability.effect
        button.menu = UIMenu(title: "Lead ability", children: SafariLeadAbility.allCases.map { option in
            UIAction(title: option.title, subtitle: option.effect, state: option == ability ? .on : .off) { [weak self] _ in self?.onChange?(option) }
        })
    }
}
