import UIKit

final class UnownTargetPickerTVC: UITableViewController, UISearchResultsUpdating {
    fileprivate struct Section {
        let title: String
        let candidates: [UnownTargetCandidate]
    }

    fileprivate static let cellIdentifier = "unownTargetCell"

    fileprivate let letter: UnownLetter
    fileprivate let candidates: [UnownTargetCandidate]
    fileprivate let selectedNumber: Int?
    fileprivate let onPick: (Int) -> Void
    fileprivate let searchController = UISearchController(searchResultsController: nil)
    fileprivate var sections = [Section]()

    init(letter: UnownLetter, candidates: [UnownTargetCandidate], selectedNumber: Int?, onPick: @escaping (Int) -> Void) {
        self.letter = letter
        self.candidates = candidates
        self.selectedNumber = selectedNumber
        self.onPick = onPick
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = letter.candidatesTitle
        navigationItem.largeTitleDisplayMode = .never
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Search Pokémon"
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.keyboardDismissMode = .onDrag
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: UnownTargetPickerTVC.cellIdentifier)
        reloadSections()
    }

    func updateSearchResults(for searchController: UISearchController) {
        reloadSections()
    }

    fileprivate func reloadSections() {
        let searchText = searchController.searchBar.text ?? ""
        let matching = candidates.filter { searchText.isEmpty || $0.name.localizedStandardContains(searchText) }
        let isScopeLimited = candidates.contains { !$0.isInScope }
        sections = [
            Section(title: isScopeLimited ? "In your hunting scope" : "Pokémon", candidates: matching.filter { $0.isInScope }),
            Section(title: "Outside your hunting scope", candidates: matching.filter { !$0.isInScope })
        ].filter { !$0.candidates.isEmpty }
        tableView.reloadData()
    }

    // MARK: Table view

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].candidates.count
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return SectionHeaderView.make(for: tableView, title: "\(sections[section].title) · \(sections[section].candidates.count.grouped)")
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return section == sections.count - 1 ? "Pokémon that can't be shiny in any game are left out." : nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: UnownTargetPickerTVC.cellIdentifier, for: indexPath)
        let candidate = sections[indexPath.section].candidates[indexPath.row]
        var content = UIListContentConfiguration.subtitleCell()
        content.text = candidate.name
        content.textProperties.font = UIFont.make(.body, weight: .semibold)
        content.textProperties.color = Color.textPrimary
        let number = String(format: "No. %03d", candidate.number + 1)
        content.secondaryText = candidate.catchCount == 0 ? number : "\(number) · \(candidate.catchCount) caught"
        content.secondaryTextProperties.font = UIFont.make(.footnote, monospacedDigits: true)
        content.secondaryTextProperties.color = Color.textTertiary
        content.image = PokemonSprites.makeImage(pokemonName: candidate.name)
        content.imageProperties.maximumSize = CGSize(width: 56, height: 56)
        content.imageProperties.reservedLayoutSize = CGSize(width: 56, height: 56)
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.tintColor = Color.accent
        cell.accessoryType = candidate.number == selectedNumber ? .checkmark : .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onPick(sections[indexPath.section].candidates[indexPath.row].number)
        navigationController?.popViewController(animated: true)
    }
}
