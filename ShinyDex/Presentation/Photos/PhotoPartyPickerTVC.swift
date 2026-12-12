import UIKit

final class PhotoPartyPickerTVC: UITableViewController, UISearchBarDelegate {
    fileprivate static let cellIdentifier = "photoPartyCell"

    fileprivate let allSections: [(title: String, pokemon: [CatchSummary])]
    fileprivate var sections = [(title: String, pokemon: [CatchSummary])]()
    fileprivate let searchBar = UISearchBar()
    fileprivate var selectedIds: [CatchID]
    fileprivate let onChange: ([CatchID]) -> Void

    init(candidates: PhotoCandidates, selectedIds: [CatchID], onChange: @escaping ([CatchID]) -> Void) {
        allSections = [("Caught in \(candidates.game.title)", candidates.caughtInGame), ("Caught in other games", candidates.caughtElsewhere)]
            .filter { !$0.1.isEmpty }
        sections = allSections
        self.selectedIds = selectedIds
        self.onChange = onChange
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
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: PhotoPartyPickerTVC.cellIdentifier)
        tableView.keyboardDismissMode = .onDrag
        if !allSections.isEmpty {
            searchBar.delegate = self
            searchBar.placeholder = "Search by name or game"
            searchBar.searchBarStyle = .minimal
            searchBar.returnKeyType = .done
            searchBar.sizeToFit()
            tableView.tableHeaderView = searchBar
        }
        updateEmptyState()
        updateTitle()
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        sections = query.isEmpty ? allSections : allSections
            .map { section in (section.title, section.pokemon.filter { PhotoPartyPickerTVC.matches($0, query: query) }) }
            .filter { !$0.1.isEmpty }
        tableView.reloadData()
        updateEmptyState()
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    fileprivate static func matches(_ pokemon: CatchSummary, query: String) -> Bool {
        let names = [pokemon.nickname, pokemon.speciesTitle, pokemon.pokemonName, pokemon.game.rawValue].compactMap { $0 }
        return names.contains { $0.lowercased().contains(query) }
    }

    fileprivate func updateEmptyState() {
        if allSections.isEmpty {
            tableView.backgroundView = EmptyStateView(symbolName: "sparkles", title: "No shinies to pick", message: "Catch a shiny from the first four generations to bring it along.")
        }
        else {
            tableView.backgroundView = sections.isEmpty ? EmptyStateView(symbolName: "magnifyingglass", title: "No matches", message: "Try another name or game.") : nil
        }
    }

    fileprivate func updateTitle() {
        title = "Party \(selectedIds.count) of \(Photo.maximumMembers)"
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].pokemon.count
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return SectionHeaderView.make(for: tableView, title: sections[section].title)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let pokemon = sections[indexPath.section].pokemon[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: PhotoPartyPickerTVC.cellIdentifier, for: indexPath)
        var content = UIListContentConfiguration.subtitleCell()
        content.image = pokemon.spriteImage
        content.imageProperties.maximumSize = CGSize(width: 48, height: 48)
        content.text = pokemon.nickname ?? pokemon.speciesTitle
        content.textProperties.font = UIFont.make(.body, weight: .semibold)
        content.textProperties.color = Color.textPrimary
        content.secondaryText = [pokemon.nickname == nil ? nil : pokemon.speciesTitle, pokemon.game.rawValue].compactMap { $0 }.joined(separator: " · ")
        content.secondaryTextProperties.font = UIFont.make(.subheadline, weight: .regular)
        content.secondaryTextProperties.color = Color.textTertiary
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.tintColor = Color.accent
        cell.accessoryType = selectedIds.contains(pokemon.id) ? .checkmark : .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let id = sections[indexPath.section].pokemon[indexPath.row].id
        if let index = selectedIds.firstIndex(of: id) {
            selectedIds.remove(at: index)
        }
        else if selectedIds.count < Photo.maximumMembers {
            selectedIds.append(id)
        }
        else {
            Haptics.playWarning()
            return
        }
        Haptics.tap()
        tableView.reloadRows(at: [indexPath], with: .none)
        updateTitle()
        onChange(selectedIds)
    }
}
