import UIKit

class LocationsOverviewTVC: UITableViewController {
    fileprivate struct Section {
        let title: String
        let footer: String?
        var games: [LocationsOverview.GameSummary] = []
        var places: [HuntPlaces.Place] = []
        var tagsHuntingGame = true

        var rowCount: Int {
            return places.isEmpty ? games.count : places.count
        }
    }

    fileprivate static let bestGameCount = 3

    fileprivate let container: AppContainer
    fileprivate let number: Int
    fileprivate let onHuntGameChanged: () -> Void
    fileprivate var overview: LocationsOverview?
    fileprivate var huntPlaces: HuntPlaces?
    fileprivate var sections = [Section]()

    init(container: AppContainer, number: Int, onHuntGameChanged: @escaping () -> Void = {}) {
        self.container = container
        self.number = number
        self.onHuntGameChanged = onHuntGameChanged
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
        tableView.register(GameLocationCell.self, forCellReuseIdentifier: GameLocationCell.reuseIdentifier)
        tableView.register(HuntPlaceCell.self, forCellReuseIdentifier: HuntPlaceCell.reuseIdentifier)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    fileprivate func reload() {
        overview = container.getLocationsOverview.handle(GetLocationsOverviewQuery(number: number))
        huntPlaces = container.getHuntPlaces.handle(GetHuntPlacesQuery(number: number))
        title = overview.map { "Where to find \($0.pokemonName)" } ?? "Locations"
        sections = makeSections()
        tableView.reloadData()
    }

    fileprivate func makeSections() -> [Section] {
        guard let overview = overview else { return [] }
        var sections = [Section]()
        if let huntingGame = overview.huntingGameSummary {
            sections.append(Section(title: "Your hunt game", footer: nil, games: [huntingGame], tagsHuntingGame: false))
        }
        let bestGames = Array(overview.bestGames.prefix(LocationsOverviewTVC.bestGameCount))
        if let huntPlaces = huntPlaces, !huntPlaces.places.isEmpty {
            sections.append(Section(title: "Where to hunt", footer: LocationsOverviewTVC.makeHuntPlacesFooter(for: huntPlaces), places: huntPlaces.places))
        }
        else if !bestGames.isEmpty {
            sections.append(Section(title: "Best odds", footer: "Rates are per encounter, with the lead technique that helps most.", games: bestGames))
        }
        let generations = Dictionary(grouping: overview.games) { $0.generation }
        for generation in generations.keys.sorted() {
            sections.append(Section(title: "Generation \(generation)", footer: nil, games: generations[generation] ?? []))
        }
        return sections
    }

    fileprivate static func makeHuntPlacesFooter(for huntPlaces: HuntPlaces) -> String {
        let games: String
        if huntPlaces.isLimitedToOwnedGames {
            games = "in the games in your save files and hunting scope."
        }
        else {
            games = huntPlaces.hasOwnedGames ? "in your hunting scope, as your save files' games have no wild spots for it." : "in your hunting scope."
        }
        let odds = huntPlaces.isFullOdds ? "Full odds." : "Odds use the Shiny Charm, and Chain Fishing for rods where the game has it."
        return "Ranked by the average encounters to see this shiny, \(games) \(odds)"
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].rowCount
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return SectionHeaderView.make(for: tableView, title: sections[section].title)
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return sections[section].footer
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: GameLocationCell.reuseIdentifier, for: indexPath) as! GameLocationCell
        let section = sections[indexPath.section]
        if let place = section.places[safe: indexPath.row] {
            let cell = tableView.dequeueReusableCell(withIdentifier: HuntPlaceCell.reuseIdentifier, for: indexPath) as! HuntPlaceCell
            cell.configure(place: place)
            return cell
        }
        let summary = section.games[indexPath.row]
        cell.configure(summary: summary, isHuntingGame: section.tagsHuntingGame && summary.game == overview?.huntingGame)
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if let place = sections[indexPath.section].places[safe: indexPath.row] {
            openArea(of: place)
            return
        }
        let game = sections[indexPath.section].games[indexPath.row].game
        let locations = LocationsTVC(container: container, number: number, game: game) { [weak self] in
            self?.onHuntGameChanged()
        }
        navigationController?.pushViewController(locations, animated: true)
    }

    fileprivate func openArea(of place: HuntPlaces.Place) {
        guard let area = LocationNeighboursTVC(container: container, number: number, game: place.game, area: place.area, method: place.method,
                                               condition: place.condition, technique: place.technique?.technique) else { return }
        navigationController?.pushViewController(area, animated: true)
    }
}

fileprivate class HuntPlaceCell: UITableViewCell {
    static let reuseIdentifier = "huntPlaceCell"
    static let iconSize: CGFloat = 44

    fileprivate let iconImageView = UIImageView()
    fileprivate let gameLabel = UILabel(style: .body, weight: .semibold, color: Color.textPrimary)
    fileprivate let placeLabel = UILabel(style: .subheadline, color: Color.textSecondary, lines: 0)
    fileprivate let setupLabel = UILabel(style: .subheadline, weight: .semibold, color: Color.accent, lines: 0)
    fileprivate let oddsLabel = UILabel(style: .footnote, color: Color.textTertiary, lines: 0)
    fileprivate let encountersLabel = UILabel(style: .title3, weight: .bold, color: Color.textPrimary)
    fileprivate let encountersCaptionLabel = UILabel(style: .caption2, weight: .semibold, color: Color.textTertiary)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Color.surface
        let selectedBackground = UIView()
        selectedBackground.backgroundColor = Color.surfaceRaised
        selectedBackgroundView = selectedBackground
        accessoryType = .disclosureIndicator

        iconImageView.contentMode = .scaleAspectFit
        iconImageView.layer.magnificationFilter = .nearest
        encountersLabel.font = UIFont.make(.title3, weight: .bold, monospacedDigits: true)
        encountersLabel.textAlignment = .right
        encountersCaptionLabel.text = "ENCOUNTERS"
        encountersCaptionLabel.textAlignment = .right
        for label in [encountersLabel, encountersCaptionLabel] {
            label.setContentHuggingPriority(.required, for: .horizontal)
            label.setContentCompressionResistancePriority(.required, for: .horizontal)
        }

        let labels = UIStackView(arrangedSubviews: [gameLabel, placeLabel, setupLabel, oddsLabel])
        labels.axis = .vertical
        labels.spacing = 2
        let encounters = UIStackView(arrangedSubviews: [encountersLabel, encountersCaptionLabel])
        encounters.axis = .vertical
        encounters.alignment = .trailing
        let row = UIStackView(arrangedSubviews: [iconImageView, labels, encounters])
        row.spacing = Spacing.medium
        row.alignment = .center
        contentView.addAutoLayoutSubviews(row)
        row.pinEdges(to: contentView, insets: UIEdgeInsets(top: Spacing.medium, left: Spacing.large, bottom: Spacing.medium, right: Spacing.small))
        NSLayoutConstraint.activate([
            iconImageView.widthAnchor.constraint(equalToConstant: HuntPlaceCell.iconSize),
            iconImageView.heightAnchor.constraint(equalToConstant: HuntPlaceCell.iconSize)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(place: HuntPlaces.Place) {
        let text = ShinyExpectationText(expectation: place.expectation)
        iconImageView.image = place.game.makeIcon(side: HuntPlaceCell.iconSize)
        gameLabel.text = place.game.displayName
        placeLabel.text = "\(place.area) · \(place.method)"
        let technique = place.technique.map { option in [option.technique.title, option.leadLevel.map { "Lv. \($0) lead" }].compactMap { $0 }.joined(separator: ", ") }
        setupLabel.text = [place.condition ?? "Any Time", technique].compactMap { $0 }.joined(separator: " · ")
        oddsLabel.text = "\(text.share) · \(text.odds) · \(text.phases) phases"
        encountersLabel.text = text.encounters
        accessibilityLabel = [place.game.displayName, place.area, place.method, setupLabel.text, oddsLabel.text, "about \(place.expectation.expectedEncounters) encounters"]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

fileprivate class GameLocationCell: UITableViewCell {
    static let reuseIdentifier = "gameLocationCell"
    static let iconSize: CGFloat = 44

    fileprivate let iconImageView = UIImageView()
    fileprivate let gameLabel = UILabel(style: .body, weight: .semibold, color: Color.textPrimary)
    fileprivate let huntingLabel = UILabel(style: .caption2, weight: .bold, color: Color.accent)
    fileprivate let verdictLabel = UILabel(style: .subheadline, color: Color.textTertiary, lines: 0)
    fileprivate let techniqueLabel = UILabel(style: .subheadline, weight: .semibold, color: Color.accent, lines: 0)
    fileprivate let rateLabel = UILabel(style: .title3, weight: .bold, color: Color.textPrimary)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Color.surface
        let selectedBackground = UIView()
        selectedBackground.backgroundColor = Color.surfaceRaised
        selectedBackgroundView = selectedBackground
        accessoryType = .disclosureIndicator

        iconImageView.contentMode = .scaleAspectFit
        iconImageView.layer.magnificationFilter = .nearest
        huntingLabel.backgroundColor = Color.accentSubtle
        huntingLabel.textAlignment = .center
        huntingLabel.layer.cornerRadius = CornerRadius.tiny
        huntingLabel.layer.masksToBounds = true
        huntingLabel.setContentHuggingPriority(.required, for: .horizontal)
        huntingLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        rateLabel.font = UIFont.make(.title3, weight: .bold, monospacedDigits: true)
        rateLabel.setContentHuggingPriority(.required, for: .horizontal)
        rateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let titleRow = UIStackView(arrangedSubviews: [gameLabel, huntingLabel, UIView()])
        titleRow.spacing = Spacing.small
        titleRow.alignment = .center
        let labels = UIStackView(arrangedSubviews: [titleRow, verdictLabel, techniqueLabel])
        labels.axis = .vertical
        labels.spacing = 2
        let row = UIStackView(arrangedSubviews: [iconImageView, labels, rateLabel])
        row.spacing = Spacing.medium
        row.alignment = .center
        contentView.addAutoLayoutSubviews(row)
        row.pinEdges(to: contentView, insets: UIEdgeInsets(top: Spacing.medium, left: Spacing.large, bottom: Spacing.medium, right: Spacing.small))
        NSLayoutConstraint.activate([
            iconImageView.widthAnchor.constraint(equalToConstant: GameLocationCell.iconSize),
            iconImageView.heightAnchor.constraint(equalToConstant: GameLocationCell.iconSize)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(summary: LocationsOverview.GameSummary, isHuntingGame: Bool) {
        iconImageView.image = summary.game.makeIcon(side: GameLocationCell.iconSize)
        gameLabel.text = summary.game.displayName
        huntingLabel.text = isHuntingGame ? " HUNTING " : nil
        huntingLabel.isHidden = !isHuntingGame
        let isHuntable = summary.availability == .catchable && summary.bestPlace != nil
        iconImageView.alpha = isHuntable ? 1 : 0.45
        gameLabel.textColor = isHuntable ? Color.textPrimary : Color.textSecondary
        verdictLabel.attributedText = GameLocationCell.makeVerdict(for: summary)
        if let place = summary.bestPlace, summary.availability == .catchable {
            rateLabel.text = place.isOneTime ? nil : "\(place.ratePercent)%"
            techniqueLabel.text = place.technique.map(GameLocationCell.describe)
        }
        else {
            rateLabel.text = nil
            techniqueLabel.text = nil
        }
        rateLabel.isHidden = rateLabel.text == nil
        techniqueLabel.isHidden = techniqueLabel.text == nil
    }

    fileprivate static func makeVerdict(for summary: LocationsOverview.GameSummary) -> NSAttributedString {
        let plain: [NSAttributedString.Key: Any] = [.font: UIFont.make(.subheadline), .foregroundColor: Color.textTertiary]
        if summary.availability == .shinyLocked || summary.guidance == .shinyLocked {
            let warning: [NSAttributedString.Key: Any] = [.font: UIFont.make(.subheadline, weight: .semibold), .foregroundColor: Color.danger]
            let text = NSMutableAttributedString(attachment: NSTextAttachment(image: UIImage.makeSymbol("lock.fill", pointSize: 12, weight: .semibold)!.withTintColor(Color.danger, renderingMode: .alwaysOriginal)))
            text.append(NSAttributedString(string: " Shiny locked", attributes: warning))
            return text
        }
        return NSAttributedString(string: describeVerdict(for: summary), attributes: plain)
    }

    fileprivate static func describeVerdict(for summary: LocationsOverview.GameSummary) -> String {
        if let place = summary.bestPlace, summary.availability == .catchable {
            let approximation = summary.isApproximate ? "≈ " : ""
            return place.isOneTime ? "\(approximation)\(place.method) at \(place.area), once" : "\(approximation)\(place.area) · \(place.method)"
        }
        switch summary.guidance {
        case .evolveFrom(let pokemon):
            return "Evolve from \(pokemon.name)"
        case .breedFrom(let pokemon):
            return "Breed from \(pokemon.name)"
        case .tradeEvolveFrom(let pokemon):
            return "Trade-evolve from \(pokemon.name)"
        case .tradeOnly:
            return "Trade only"
        case .unavailable:
            return "Not in this game"
        case .shinyLocked, .none:
            break
        }
        if summary.availability == .tradeOnly {
            return "Trade only"
        }
        return summary.hasLocationData ? "No locations found" : "No location data yet"
    }

    fileprivate static func describe(_ technique: LocationsOverview.Technique) -> String {
        let description = "\(technique.ratePercent)% \(describe(technique.kind))"
        guard let encounterPercent = technique.encounterPercent, encounterPercent < 100 else { return description }
        return "\(description), encounters \(encounterPercent)% as often"
    }

    fileprivate static func describe(_ technique: LocationsOverview.Technique.Kind) -> String {
        switch technique {
        case .repel: return "with the Repel trick"
        case .repelWithPressure: return "with Repel and a Pressure lead"
        case .keenEye: return "with a Keen Eye lead"
        case .staticAbility: return "with a Static lead"
        case .magnetPull: return "with a Magnet Pull lead"
        }
    }
}
