import UIKit

final class HuntingScopeTVC: UITableViewController {
    fileprivate enum Section {
        case games
        case fullOdds
    }

    fileprivate enum GamesRow {
        case everything
        case ownedGames
        case upToGeneration
        case newestGeneration
    }

    fileprivate let container: AppContainer
    fileprivate var details: HuntingScopeDetails
    fileprivate let sections: [Section] = [.games, .fullOdds]
    fileprivate let fullOddsSwitch = UISwitch()

    init(container: AppContainer) {
        self.container = container
        details = container.getHuntingScope.handle(GetHuntingScopeQuery())
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Hunting Scope"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        fullOddsSwitch.onTintColor = Color.accent
        fullOddsSwitch.addTarget(self, action: #selector(fullOddsChanged), for: .valueChanged)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    fileprivate func reload() {
        details = container.getHuntingScope.handle(GetHuntingScopeQuery())
        fullOddsSwitch.isOn = details.scope.isFullOddsOnly
        tableView.reloadData()
    }

    fileprivate func save(_ scope: HuntingScope) {
        container.saveHuntingScope.handle(SaveHuntingScopeCommand(scope: scope))
        reload()
    }

    fileprivate func select(_ row: GamesRow) {
        var scope = details.scope
        switch row {
        case .everything: scope.mode = .everything
        case .ownedGames: scope.mode = .ownedGames
        case .upToGeneration: scope.mode = .upToGeneration(details.scope.selectedGeneration ?? HuntingScope.highestGeneration)
        case .newestGeneration: return
        }
        save(scope)
    }

    fileprivate func selectGeneration(_ generation: Int) {
        save(HuntingScope(mode: .upToGeneration(generation), isFullOddsOnly: details.scope.isFullOddsOnly))
    }

    @objc fileprivate func fullOddsChanged() {
        var scope = details.scope
        scope.isFullOddsOnly = fullOddsSwitch.isOn
        save(scope)
    }

    fileprivate func isSelected(_ row: GamesRow) -> Bool {
        switch (row, details.scope.mode) {
        case (.everything, .everything), (.ownedGames, .ownedGames), (.upToGeneration, .upToGeneration): return true
        default: return false
        }
    }

    fileprivate var gamesRows: [GamesRow] {
        let rows: [GamesRow] = [.everything, .ownedGames, .upToGeneration]
        return details.scope.selectedGeneration == nil ? rows : rows + [.newestGeneration]
    }

    // MARK: Table view

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch sections[section] {
        case .games: return gamesRows.count
        case .fullOdds: return 1
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch sections[section] {
        case .games: return SectionHeaderView.make(for: tableView, title: "Active games")
        case .fullOdds: return SectionHeaderView.make(for: tableView, title: "Odds")
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch sections[section] {
        case .games: return makeGamesFooter()
        case .fullOdds: return "Hides the Shiny Charm and boosted methods. Only random encounters without the Shiny Charm count. \(makeCountLine())"
        }
    }

    fileprivate func makeGamesFooter() -> String {
        if !details.isLimited {
            return "Every game, Pokémon and region is shown."
        }
        let names = details.activeGames.map { $0.displayName }
        let games = names.count <= 4 ? names.joined(separator: ", ") : "\(names.count) games"
        return "Showing \(games). Pokédex, stats and achievements only count these games."
    }

    fileprivate func makeCountLine() -> String {
        let hidden = details.totalCatchCount - details.countedCatchCount
        guard hidden > 0 else { return "All \(details.totalCatchCount.grouped) shinies count." }
        return "\(details.countedCatchCount.grouped) of \(details.totalCatchCount.grouped) shinies count. The other \(hidden.grouped) stay saved and come back when you widen the scope."
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.textLabel?.font = UIFont.make(.body)
        cell.textLabel?.textColor = Color.textPrimary
        cell.detailTextLabel?.font = UIFont.make(.footnote)
        cell.detailTextLabel?.textColor = Color.textTertiary
        cell.detailTextLabel?.numberOfLines = 0
        cell.tintColor = Color.accent
        switch sections[indexPath.section] {
        case .games:
            let row = gamesRows[indexPath.row]
            configure(cell, for: row)
            cell.accessoryType = isSelected(row) ? .checkmark : .none
            if isSelected(row) {
                cell.accessibilityTraits.insert(.selected)
            }
        case .fullOdds:
            cell.textLabel?.text = "Full odds only"
            cell.selectionStyle = .none
            cell.accessoryView = fullOddsSwitch
        }
        return cell
    }

    fileprivate func configure(_ cell: UITableViewCell, for row: GamesRow) {
        switch row {
        case .everything:
            cell.textLabel?.text = "Everything"
            cell.detailTextLabel?.text = "All games from every generation"
        case .ownedGames:
            cell.textLabel?.text = "Games I own"
            let count = details.ownedGames.count
            cell.detailTextLabel?.text = count == 0 ? "Add games to your Game Collection first" : (count == 1 ? "1 game in your collection" : "\(count) games in your collection")
            cell.textLabel?.textColor = count == 0 ? Color.textTertiary : Color.textPrimary
        case .upToGeneration:
            cell.textLabel?.text = "Up to a generation"
            cell.detailTextLabel?.text = "Only games from Gen \(HuntingScope.lowestGeneration) up to the one you pick"
        case .newestGeneration:
            let generation = details.scope.selectedGeneration ?? HuntingScope.highestGeneration
            cell.textLabel?.text = "Newest generation"
            cell.detailTextLabel?.text = nil
            cell.selectionStyle = .none
            let button = UIButton.make(.pill, title: "Gen \(generation)", typeStyle: .subheadline)
            button.menu = makeGenerationMenu(selected: generation)
            button.showsMenuAsPrimaryAction = true
            button.accessibilityLabel = "Newest generation, Gen \(generation)"
            button.sizeToFit()
            cell.accessoryView = button
        }
    }

    fileprivate func makeGenerationMenu(selected: Int) -> UIMenu {
        let actions = (HuntingScope.lowestGeneration...HuntingScope.highestGeneration).map { generation in
            UIAction(title: "Up to Gen \(generation)", state: generation == selected ? .on : .off) { [weak self] _ in
                self?.selectGeneration(generation)
            }
        }
        return UIMenu(title: "Newest generation", children: actions)
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard sections[indexPath.section] == .games else { return }
        let row = gamesRows[indexPath.row]
        if row == .ownedGames && details.ownedGames.isEmpty {
            navigationController?.pushViewController(GameCollectionTVC(container: container), animated: true)
            return
        }
        select(row)
    }
}

extension HuntingScopeDetails {
    func makeSummary() -> String {
        let games: String
        switch scope.mode {
        case .everything: games = "Every game"
        case .ownedGames: games = ownedGames.isEmpty ? "Games I own (none added yet)" : "Games I own"
        case .upToGeneration(let generation): games = "Up to Gen \(generation)"
        }
        return scope.isFullOddsOnly ? "\(games) · Full odds only" : games
    }
}
