import UIKit

final class EffortTrainingTVC: UITableViewController {
    fileprivate enum Section {
        case settings
        case spots
        case species
    }

    fileprivate static let visibleSpotCount = 10
    fileprivate static let statIdentifier = "effortTrainingStatCell"
    fileprivate static let gameIdentifier = "effortTrainingGameCell"
    fileprivate static let noteIdentifier = "effortTrainingNoteCell"

    fileprivate let container: AppContainer
    fileprivate var stat: Stat
    fileprivate var game: Games
    fileprivate var lead: EffortTraining.Lead?
    fileprivate var training: EffortTraining?
    fileprivate var sections = [Section]()
    fileprivate let statControl = UISegmentedControl(items: Stat.allCases.map { $0.shortName })

    init(container: AppContainer, stat: Stat, game: Games) {
        self.container = container
        self.stat = stat
        self.game = game
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 72
        tableView.register(EffortTrainingCell.self, forCellReuseIdentifier: EffortTrainingCell.reuseIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: EffortTrainingTVC.statIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: EffortTrainingTVC.gameIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: EffortTrainingTVC.noteIdentifier)
        statControl.addTarget(self, action: #selector(statChanged), for: .valueChanged)
        reload()
    }

    fileprivate func reload() {
        training = container.getEffortTraining.handle(GetEffortTrainingQuery(stat: stat, game: game, lead: lead))
        title = "\(stat.name) EVs"
        statControl.selectedSegmentIndex = stat.rawValue
        sections = [.settings] + (training?.givesEffortValues == true ? [.spots, .species] : [])
        tableView.reloadData()
    }

    @objc fileprivate func statChanged() {
        stat = Stat.allCases[statControl.selectedSegmentIndex]
        reload()
    }

    fileprivate func chooseGame() {
        guard let training = training else { return }
        let choices = training.games.map { GameChoice(game: $0, availability: .catchable, isApproximate: false) }
        let picker = GameSelector.make(choices: choices, selectedGame: game, caption: "Training in") { [weak self] game in
            self?.game = game
            self?.reload()
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func chooseLead(from cell: UITableViewCell?) {
        guard let training = training else { return }
        let sheet = UIAlertController(title: "Lead", message: nil, preferredStyle: .actionSheet)
        for choice in [nil] + training.leads.map(Optional.some) {
            sheet.addAction(UIAlertAction(title: choice?.title ?? "No ability", style: .default) { [weak self] _ in
                self?.lead = choice
                self?.reload()
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = cell ?? tableView
        sheet.popoverPresentationController?.sourceRect = cell?.bounds ?? .zero
        present(sheet, animated: true)
    }

    fileprivate var visibleSpots: [EffortTraining.Spot] {
        return Array((training?.spots ?? []).prefix(EffortTrainingTVC.visibleSpotCount))
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch sections[section] {
        case .settings: return training?.leads.isEmpty == false ? 3 : 2
        case .spots: return max(visibleSpots.count, 1)
        case .species: return max(training?.species.count ?? 0, 1)
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch sections[section] {
        case .settings: return nil
        case .spots: return SectionHeaderView.make(for: tableView, title: "Best places")
        case .species: return SectionHeaderView.make(for: tableView, title: "Pokémon that give \(stat.name)")
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard let training = training else { return nil }
        switch sections[section] {
        case .settings:
            guard training.givesEffortValues else { return "Pokémon in \(game.displayName) don't give EVs. Choose a game from Ruby and Sapphire onwards." }
            return training.leads.isEmpty ? nil : "A lead with Static or Magnet Pull meets Electric or Steel Pokémon more often. Rates are without the Repel trick."
        case .spots:
            guard !training.spots.isEmpty else { return nil }
            return "Pokémon here that give only \(stat.name) EVs, and how often you meet one. Run from the rest. Pokérus and the Macho Brace double EVs, and a Power item adds extra to its stat."
        case .species:
            return training.hasLocationData ? "Pokémon that give only \(stat.name) EVs, easiest to find first, with where each appears most often in \(game.displayName)." : nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let training = training else { return UITableViewCell() }
        switch sections[indexPath.section] {
        case .settings:
            switch indexPath.row {
            case 0: return makeStatCell(at: indexPath)
            case 1: return makeValueCell(at: indexPath, title: "Training in", value: game.displayName)
            default: return makeValueCell(at: indexPath, title: "Lead", value: lead?.title ?? "No ability")
            }
        case .spots:
            guard let spot = visibleSpots[safe: indexPath.row] else {
                let text = training.hasLocationData ? "No wild Pokémon give \(stat.name) EVs in \(game.displayName)" : "No encounter data for \(game.displayName) yet"
                return makeNoteCell(at: indexPath, text: text)
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: EffortTrainingCell.reuseIdentifier, for: indexPath) as! EffortTrainingCell
            cell.configure(spot: spot, stat: stat)
            return cell
        case .species:
            guard let species = training.species[safe: indexPath.row] else {
                return makeNoteCell(at: indexPath, text: "No Pokémon give \(stat.name) EVs in \(game.displayName)")
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: EffortTrainingCell.reuseIdentifier, for: indexPath) as! EffortTrainingCell
            cell.configure(species: species, stat: stat, hasLocationData: training.hasLocationData)
            return cell
        }
    }

    fileprivate func makeStatCell(at indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: EffortTrainingTVC.statIdentifier, for: indexPath)
        cell.backgroundColor = Color.surface
        cell.selectionStyle = .none
        if statControl.superview != cell.contentView {
            statControl.removeFromSuperview()
            cell.contentView.addAutoLayoutSubviews(statControl)
            statControl.pinEdges(to: cell.contentView, insets: UIEdgeInsets(top: Spacing.small, left: Spacing.medium, bottom: Spacing.small, right: Spacing.medium))
        }
        return cell
    }

    fileprivate func makeValueCell(at indexPath: IndexPath, title: String, value: String) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: EffortTrainingTVC.gameIdentifier, for: indexPath)
        var content = UIListContentConfiguration.valueCell()
        content.text = title
        content.secondaryText = value
        content.textProperties.font = UIFont.make(.body)
        content.textProperties.color = Color.textPrimary
        content.secondaryTextProperties.font = UIFont.make(.body)
        content.secondaryTextProperties.color = Color.textTertiary
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.selectionStyle = .default
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    fileprivate func makeNoteCell(at indexPath: IndexPath, text: String) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: EffortTrainingTVC.noteIdentifier, for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = text
        content.textProperties.font = UIFont.make(.subheadline)
        content.textProperties.color = Color.textTertiary
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.selectionStyle = .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch sections[indexPath.section] {
        case .settings:
            switch indexPath.row {
            case 1: chooseGame()
            case 2: chooseLead(from: tableView.cellForRow(at: indexPath))
            default: break
            }
        case .spots:
            guard let spot = visibleSpots[safe: indexPath.row], let lead = spot.givers.first,
                  let neighbours = LocationNeighboursTVC(container: container, number: lead.number, game: game, area: spot.area, method: spot.method, condition: lead.condition) else { return }
            navigationController?.pushViewController(neighbours, animated: true)
        case .species:
            guard let species = training?.species[safe: indexPath.row], training?.hasLocationData == true else { return }
            navigationController?.pushViewController(LocationsTVC(container: container, number: species.number, game: game), animated: true)
        }
    }
}

final class EffortTrainingCell: UITableViewCell {
    static let reuseIdentifier = "effortTrainingCell"
    fileprivate static let spriteSide: CGFloat = 56

    fileprivate let spriteImageView = UIImageView()
    fileprivate let nameLabel = UILabel(style: .body, weight: .semibold, lines: 0)
    fileprivate let detailLabel = UILabel(style: .footnote, color: Color.textTertiary, lines: 0)
    fileprivate let valueLabel = UILabel(style: .title3, weight: .bold)
    fileprivate let valueCaptionLabel = UILabel(style: .caption2, color: Color.textTertiary)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Color.surface
        let selectedBackground = UIView()
        selectedBackground.backgroundColor = Color.surfaceRaised
        selectedBackgroundView = selectedBackground
        spriteImageView.contentMode = .scaleAspectFit
        spriteImageView.layer.magnificationFilter = .nearest
        valueLabel.font = UIFont.make(.title3, weight: .bold, monospacedDigits: true)
        valueLabel.textAlignment = .right
        valueCaptionLabel.textAlignment = .right
        let labels = UIStackView(arrangedSubviews: [nameLabel, detailLabel])
        labels.axis = .vertical
        labels.spacing = 2
        [valueLabel, valueCaptionLabel].forEach { label in
            label.setContentHuggingPriority(.required, for: .horizontal)
            label.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        [nameLabel, detailLabel].forEach { $0.setContentCompressionResistancePriority(.defaultLow, for: .horizontal) }
        let value = UIStackView(arrangedSubviews: [valueLabel, valueCaptionLabel])
        value.axis = .vertical
        value.alignment = .trailing
        let row = UIStackView(arrangedSubviews: [spriteImageView, labels, value])
        row.alignment = .center
        row.spacing = Spacing.medium
        contentView.addAutoLayoutSubviews(row)
        row.pinEdges(to: contentView, insets: UIEdgeInsets(top: Spacing.extraSmall, left: Spacing.small, bottom: Spacing.extraSmall, right: Spacing.small))
        NSLayoutConstraint.activate([
            spriteImageView.widthAnchor.constraint(equalToConstant: EffortTrainingCell.spriteSide),
            spriteImageView.heightAnchor.constraint(equalToConstant: EffortTrainingCell.spriteSide)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(spot: EffortTraining.Spot, stat: Stat) {
        spriteImageView.image = spot.givers.first.flatMap { PokemonSprites.makeImage(pokemonName: $0.name) }
        nameLabel.text = spot.area
        let setup = [spot.method, spot.condition].compactMap { $0 }.joined(separator: " · ")
        let givers = spot.givers.map { giver in "\(giver.name) \(giver.sharePercent)%" + (giver.amount > 1 ? " (+\(giver.amount))" : "") }.joined(separator: ", ")
        detailLabel.text = "\(setup)\n\(givers)"
        let amounts = spot.givers.map { $0.amount }
        let lowest = amounts.min() ?? 0, highest = amounts.max() ?? 0
        let amountText = lowest == highest ? "+\(highest)" : "+\(lowest)–\(highest)"
        valueLabel.text = amountText
        valueLabel.textColor = Color.accent
        valueCaptionLabel.text = "\(spot.givingPercent)% of encounters"
        accessoryType = .disclosureIndicator
        selectionStyle = .default
        accessibilityLabel = "\(spot.area), \(setup), \(amountText) \(stat.name) EVs in \(spot.givingPercent)% of encounters, \(givers)"
        accessibilityHint = "Shows every Pokémon you can meet here."
    }

    func configure(species: EffortTraining.Species, stat: Stat, hasLocationData: Bool) {
        spriteImageView.image = PokemonSprites.makeImage(pokemonName: species.name)
        nameLabel.text = species.name
        let place = species.bestPlace.map { place in
            [place.area, place.method, place.condition, "\(place.ratePercent)%"].compactMap { $0 }.joined(separator: " · ")
        }
        detailLabel.text = place
        valueLabel.text = "+\(species.amount)"
        valueLabel.textColor = Color.textPrimary
        valueCaptionLabel.text = stat.shortName
        accessoryType = hasLocationData ? .disclosureIndicator : .none
        selectionStyle = hasLocationData ? .default : .none
        accessibilityLabel = ["\(species.name) gives \(species.amount) \(stat.name)", place].compactMap { $0 }.joined(separator: ", ")
        accessibilityHint = hasLocationData ? "Shows where to find \(species.name)." : nil
    }
}

extension EffortTraining.Lead {
    var title: String {
        switch self {
        case .staticAbility: return "Static"
        case .magnetPull: return "Magnet Pull"
        }
    }
}
