import UIKit

final class SafariZoneVC: UITableViewController {
    fileprivate enum Section {
        case conditions
        case lead
        case layout
        case area(Int)
    }

    fileprivate let container: AppContainer
    fileprivate var overview: SafariZoneOverview
    fileprivate var sections = [Section]()
    fileprivate lazy var timeCell: CatchRateSegmentCell = {
        let cell = CatchRateSegmentCell(title: "Time of day", items: SafariTimeOfDay.allCases.map { $0.title })
        cell.onChange = { [weak self] index in self?.update(.timeOfDay(SafariTimeOfDay.allCases[index])) }
        return cell
    }()
    fileprivate lazy var methodCell: CatchRateSegmentCell = {
        let cell = CatchRateSegmentCell(title: "Encounter", items: SafariEncounterMethod.allCases.map { $0.shortTitle })
        cell.onChange = { [weak self] index in self?.update(.method(SafariEncounterMethod.allCases[index])) }
        return cell
    }()

    fileprivate lazy var leadControls = SafariLeadControls(presenter: self) { [weak self] change in self?.update(change) }

    init(container: AppContainer) {
        self.container = container
        overview = container.getSafariZone.handle(GetSafariZoneQuery())
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Safari Zone"
        navigationItem.largeTitleDisplayMode = .always
        navigationItem.rightBarButtonItems = [UIBarButtonItem(title: "Reset", style: .plain, target: self, action: #selector(resetPressed)),
                                              SafariObjectGuideVC.makeBarButton(container: container, presentingFrom: self)]
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        tableView.register(SafariEncounterCell.self, forCellReuseIdentifier: SafariEncounterCell.reuseIdentifier)
        tableView.register(SafariLayoutCell.self, forCellReuseIdentifier: SafariLayoutCell.reuseIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: SafariZoneVC.noteIdentifier)
        reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    fileprivate static let noteIdentifier = "safariNoteCell"

    fileprivate func reload() {
        overview = container.getSafariZone.handle(GetSafariZoneQuery())
        sections = [.conditions, .lead, .layout] + overview.slots.indices.map { .area($0) }
        leadControls.update(lead: overview.lead, method: overview.method)
        timeCell.control.selectedSegmentIndex = SafariTimeOfDay.allCases.firstIndex(of: overview.timeOfDay) ?? 0
        methodCell.control.selectedSegmentIndex = SafariEncounterMethod.allCases.firstIndex(of: overview.method) ?? 0
        methodCell.subtitleLabel.text = overview.method.title
        methodCell.subtitleLabel.isHidden = false
        tableView.reloadData()
    }

    fileprivate func update(_ change: UpdateSafariZoneCommand.Change) {
        container.updateSafariZone.handle(UpdateSafariZoneCommand(change: change))
        reload()
    }

    fileprivate func openArea(at slot: Int) {
        navigationController?.pushViewController(SafariAreaVC(container: container, slot: slot), animated: true)
    }

    @objc fileprivate func resetPressed() {
        let alert = UIAlertController(title: "Reset the Safari Zone?", message: "Every area goes back to no objects and no days, in the starting layout.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Reset", style: .destructive) { [weak self] _ in self?.update(.reset) })
        present(alert, animated: true)
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch sections[section] {
        case .conditions: return 2
        case .lead: return leadControls.cells.count
        case .layout: return 1
        case .area(let slot): return max(overview.slots[slot].encounters.count, 1)
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch sections[section] {
        case .conditions: return SectionHeaderView.make(for: tableView, title: "Conditions")
        case .lead: return SectionHeaderView.make(for: tableView, title: "Lead Pokémon")
        case .layout: return SectionHeaderView.make(for: tableView, title: "Layout")
        case .area(let slot): return SectionHeaderView.make(for: tableView, title: makeAreaTitle(overview.slots[slot]))
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch sections[indexPath.section] {
        case .conditions:
            return indexPath.row == 0 ? timeCell : methodCell
        case .lead:
            return leadControls.cells[indexPath.row]
        case .layout:
            let cell = tableView.dequeueReusableCell(withIdentifier: SafariLayoutCell.reuseIdentifier, for: indexPath) as! SafariLayoutCell
            cell.configure(slots: overview.slots)
            cell.onSelect = { [weak self] slot in self?.openArea(at: slot) }
            return cell
        case .area(let slot):
            let summary = overview.slots[slot]
            guard summary.encounters.indices.contains(indexPath.row) else {
                return makeNoteCell(at: indexPath, text: summary.hasWater ? "Nothing to find" : "No water in the \(summary.area.title) area")
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: SafariEncounterCell.reuseIdentifier, for: indexPath) as! SafariEncounterCell
            cell.configure(encounter: summary.encounters[indexPath.row])
            cell.selectionStyle = .default
            return cell
        }
    }

    fileprivate func makeAreaTitle(_ summary: SafariSlotSummary) -> String {
        guard !summary.encounters.isEmpty, abs(summary.relativeSpeed - 1) > 0.0005 else { return summary.area.title }
        return "\(summary.area.title) · \(SafariPercentText.format(summary.relativeSpeed * 100)) pace"
    }

    fileprivate func makeNoteCell(at indexPath: IndexPath, text: String) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SafariZoneVC.noteIdentifier, for: indexPath)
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
        if case .area(let slot) = sections[indexPath.section] {
            openArea(at: slot)
        }
    }
}
