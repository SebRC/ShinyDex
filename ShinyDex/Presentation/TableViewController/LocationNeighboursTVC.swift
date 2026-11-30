import UIKit

final class LocationNeighboursTVC: UITableViewController {
    fileprivate enum Section: Int, CaseIterable {
        case target
        case neighbours
    }

    fileprivate static let noteIdentifier = "locationNeighboursNoteCell"

    fileprivate let container: AppContainer
    fileprivate let neighbours: LocationNeighbours
    fileprivate let game: Games

    init(container: AppContainer, neighbours: LocationNeighbours, game: Games) {
        self.container = container
        self.neighbours = neighbours
        self.game = game
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = neighbours.area
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 64
        tableView.register(LocationSpeciesCell.self, forCellReuseIdentifier: LocationSpeciesCell.reuseIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: LocationNeighboursTVC.noteIdentifier)
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .target: return 1
        case .neighbours: return max(neighbours.neighbours.count, 1)
        case nil: return 0
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch Section(rawValue: section) {
        case .target: return SectionHeaderView.make(for: tableView, title: neighbours.method)
        case .neighbours: return SectionHeaderView.make(for: tableView, title: "Also found here")
        case nil: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard Section(rawValue: section) == .neighbours else { return nil }
        let base = "Pokémon you can meet here with the same method, at the same times and in the same situation."
        guard let lead = neighbours.repelLeadLevel else { return base }
        return base + " Cleared by Repel means a Repel with a Lv. \(lead) lead keeps it away."
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section) {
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
        case nil:
            return UITableViewCell()
        }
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
        guard Section(rawValue: indexPath.section) == .neighbours, neighbours.neighbours.indices.contains(indexPath.row) else { return }
        let species = neighbours.neighbours[indexPath.row]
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
