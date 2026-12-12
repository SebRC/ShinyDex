import UIKit

final class LocationNeighboursTVC: UITableViewController {
    fileprivate enum Section {
        case setup
        case expectation
        case target
        case neighbours
    }

    fileprivate static let noteIdentifier = "locationNeighboursNoteCell"

    fileprivate let container: AppContainer
    fileprivate let number: Int
    fileprivate let game: Games
    fileprivate let area: String
    fileprivate var method: String
    fileprivate var condition: String?
    fileprivate var technique: EncounterArea.Technique?
    fileprivate var neighbours: LocationNeighbours?
    fileprivate var sections = [Section]()

    init?(container: AppContainer, number: Int, game: Games, area: String, method: String, condition: String?, technique: EncounterArea.Technique? = nil) {
        self.container = container
        self.number = number
        self.game = game
        self.area = area
        self.method = method
        self.condition = condition
        self.technique = technique
        super.init(style: .insetGrouped)
        reload()
        guard neighbours != nil else { return nil }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = area
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 64
        tableView.register(LocationSpeciesCell.self, forCellReuseIdentifier: LocationSpeciesCell.reuseIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: LocationNeighboursTVC.noteIdentifier)
    }

    fileprivate func reload() {
        let query = GetLocationNeighboursQuery(number: number, game: game, area: area, method: method, condition: condition, technique: technique)
        neighbours = container.getLocationNeighbours.handle(query)
        technique = neighbours?.technique
        sections = (makeSetupRows().isEmpty ? [] : [.setup]) + (neighbours?.expectation == nil ? [] : [.expectation]) + [.target, .neighbours]
        if isViewLoaded {
            tableView.reloadData()
        }
    }

    fileprivate func findChosenSetup() -> EncounterArea? {
        return neighbours.flatMap { neighbours in neighbours.setups.first { $0.id == neighbours.setupId } }
    }

    fileprivate func makeSetupRows() -> [MenuCard.Row] {
        guard let setups = neighbours?.setups, let chosen = findChosenSetup() else { return [] }
        var rows = [MenuCard.Row]()
        let methods = setups.map { $0.method }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        if methods.count > 1 {
            let actions = methods.map { method in
                MenuCard.makeAction(title: method, subtitle: nil, isSelected: method == chosen.method) { [weak self] in self?.chooseMethod(method) }
            }
            rows.append(MenuCard.Row(title: "Method", value: chosen.method, menu: UIMenu(children: actions)))
        }
        let times = setups.filter { $0.method == chosen.method }
        if times.count > 1 {
            let actions = times.map { setup in
                MenuCard.makeAction(title: setup.timeTitle, subtitle: "\(setup.ratePercent)%", isSelected: setup.id == chosen.id) { [weak self] in self?.choose(setup) }
            }
            rows.append(MenuCard.Row(title: "Time", value: chosen.timeTitle, menu: UIMenu(children: actions)))
        }
        if !chosen.techniques.isEmpty {
            let chosenTechnique = chosen.techniques.first { $0.technique == technique }
            let noneAction = MenuCard.makeAction(title: "No Technique", subtitle: "\(chosen.ratePercent)%", isSelected: chosenTechnique == nil) { [weak self] in
                self?.chooseTechnique(nil)
            }
            let actions = chosen.techniques.map { option in
                MenuCard.makeAction(title: option.technique.title, subtitle: option.subtitle, isSelected: option.technique == technique) { [weak self] in
                    self?.chooseTechnique(option.technique)
                }
            }
            rows.append(MenuCard.Row(title: "Technique", value: chosenTechnique?.technique.title ?? "None", menu: UIMenu(children: [noneAction] + actions)))
        }
        return rows
    }

    fileprivate func chooseMethod(_ newMethod: String) {
        guard let best = neighbours?.setups.filter({ $0.method == newMethod }).max(by: { $0.ratePercent < $1.ratePercent }) else { return }
        choose(best)
    }

    fileprivate func choose(_ setup: EncounterArea) {
        method = setup.method
        condition = setup.condition
        reload()
    }

    fileprivate func chooseTechnique(_ newTechnique: EncounterArea.Technique?) {
        technique = newTechnique
        reload()
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch sections[section] {
        case .setup, .expectation, .target: return 1
        case .neighbours: return max(neighbours?.neighbours.count ?? 0, 1)
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch sections[section] {
        case .setup: return SectionHeaderView.make(for: tableView, title: "Encounters")
        case .expectation: return SectionHeaderView.make(for: tableView, title: "Finding the shiny")
        case .target: return SectionHeaderView.make(for: tableView, title: neighbours?.method)
        case .neighbours: return SectionHeaderView.make(for: tableView, title: "Also found here")
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch sections[section] {
        case .setup:
            return technique?.explanation
        case .expectation:
            guard let expectation = neighbours?.expectation, let name = neighbours?.target.name else { return nil }
            let text = ShinyExpectationText(expectation: expectation)
            return "\(name) is \(text.share) of encounters here at \(text.odds) (\(text.settings)). Phases are shinies of the other Pokémon here, met before \(name)."
        case .target:
            return nil
        case .neighbours:
            let base = "Pokémon you can meet here with the same method, at the same times and in the same situation."
            guard let lead = neighbours?.repelLeadLevel else { return base }
            return base + " Cleared by Repel means a Repel with a Lv. \(lead) lead keeps it away."
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let neighbours = neighbours else { return UITableViewCell() }
        switch sections[indexPath.section] {
        case .setup:
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.backgroundColor = Color.surface
            cell.selectionStyle = .none
            let stack = MenuCard.makeStack(rows: makeSetupRows())
            cell.contentView.addAutoLayoutSubviews(stack)
            stack.pinEdges(to: cell.contentView, insets: UIEdgeInsets(top: Spacing.small, left: Spacing.large, bottom: Spacing.small, right: Spacing.small))
            return cell
        case .expectation:
            return makeExpectationCell()
        case .target:
            let cell = tableView.dequeueReusableCell(withIdentifier: LocationSpeciesCell.reuseIdentifier, for: indexPath) as! LocationSpeciesCell
            cell.configure(species: neighbours.target, isTarget: true)
            return cell
        case .neighbours:
            guard neighbours.neighbours.indices.contains(indexPath.row) else {
                return makeNoteCell(at: indexPath, text: "No other Pokémon here with this method")
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: LocationSpeciesCell.reuseIdentifier, for: indexPath) as! LocationSpeciesCell
            cell.configure(species: neighbours.neighbours[indexPath.row], isTarget: false)
            return cell
        }
    }

    fileprivate func makeExpectationCell() -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundColor = .clear
        cell.selectionStyle = .none
        guard let expectation = neighbours?.expectation else { return cell }
        let text = ShinyExpectationText(expectation: expectation)
        let encounters = StatTile(caption: "Encounters", value: text.encounters, detail: "On average", isValueEmphasized: true)
        let phases = StatTile(caption: "Shiny phases", value: text.phases, detail: "Before the target")
        let tiles = UIStackView(arrangedSubviews: [encounters, phases])
        tiles.spacing = Spacing.small
        tiles.distribution = .fillEqually
        cell.contentView.addAutoLayoutSubviews(tiles)
        tiles.pinEdges(to: cell.contentView)
        return cell
    }

    fileprivate func makeNoteCell(at indexPath: IndexPath, text: String) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: LocationNeighboursTVC.noteIdentifier, for: indexPath)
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
        guard sections[indexPath.section] == .neighbours, let species = neighbours?.neighbours[safe: indexPath.row] else { return }
        navigationController?.pushViewController(LocationsTVC(container: container, number: species.number, game: game), animated: true)
    }
}

final class LocationSpeciesCell: UITableViewCell {
    static let reuseIdentifier = "locationSpeciesCell"
    fileprivate static let spriteSide: CGFloat = 56

    fileprivate let spriteImageView = UIImageView()
    fileprivate let nameLabel = UILabel(style: .body, weight: .semibold)
    fileprivate let detailLabel = UILabel(style: .footnote, color: Color.textTertiary, lines: 0)
    fileprivate let rateLabel = UILabel(style: .title3, weight: .bold)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Color.surface
        let selectedBackground = UIView()
        selectedBackground.backgroundColor = Color.surfaceRaised
        selectedBackgroundView = selectedBackground
        spriteImageView.contentMode = .scaleAspectFit
        spriteImageView.layer.magnificationFilter = .nearest
        rateLabel.font = UIFont.make(.title3, weight: .bold, monospacedDigits: true)
        rateLabel.setContentHuggingPriority(.required, for: .horizontal)
        rateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let labels = UIStackView(arrangedSubviews: [nameLabel, detailLabel])
        labels.axis = .vertical
        labels.spacing = 2
        let row = UIStackView(arrangedSubviews: [spriteImageView, labels, rateLabel])
        row.alignment = .center
        row.spacing = Spacing.medium
        contentView.addAutoLayoutSubviews(row)
        row.pinEdges(to: contentView, insets: UIEdgeInsets(top: Spacing.extraSmall, left: Spacing.small, bottom: Spacing.extraSmall, right: Spacing.small))
        NSLayoutConstraint.activate([
            spriteImageView.widthAnchor.constraint(equalToConstant: LocationSpeciesCell.spriteSide),
            spriteImageView.heightAnchor.constraint(equalToConstant: LocationSpeciesCell.spriteSide)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(species: LocationNeighbours.Species, isTarget: Bool) {
        spriteImageView.image = PokemonSprites.makeImage(pokemonName: species.name)
        spriteImageView.alpha = species.isClearedByRepel ? 0.45 : 1
        nameLabel.text = species.name
        let levels: String?
        if species.maximumLevel == 0 {
            levels = nil
        } else {
            levels = species.minimumLevel == species.maximumLevel ? "Lv. \(species.minimumLevel)" : "Lv. \(species.minimumLevel)–\(species.maximumLevel)"
        }
        let detail = NSMutableAttributedString(string: [levels, species.condition].compactMap { $0 }.joined(separator: " · "),
                                               attributes: [.foregroundColor: Color.textTertiary])
        if species.isClearedByRepel {
            detail.append(NSAttributedString(string: (detail.length > 0 ? "\n" : "") + "Cleared by Repel", attributes: [.foregroundColor: Color.accent]))
        }
        detailLabel.attributedText = detail
        rateLabel.text = species.isOneTime ? nil : "\(species.ratePercent)%"
        rateLabel.textColor = isTarget ? Color.accent : Color.textPrimary
        selectionStyle = isTarget ? .none : .default
        accessoryType = isTarget ? .none : .disclosureIndicator
        accessibilityLabel = [species.name, levels, species.condition, species.isOneTime ? nil : "\(species.ratePercent) percent",
                              species.isClearedByRepel ? "cleared by Repel" : nil].compactMap { $0 }.joined(separator: ", ")
        accessibilityHint = isTarget ? nil : "Shows where else \(species.name) can be found."
    }
}
