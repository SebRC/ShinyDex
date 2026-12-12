import UIKit

final class SafariAreaVC: UITableViewController {
    fileprivate enum Section: Int, CaseIterable {
        case days
        case objects
        case conditions
        case lead
        case repelOptions
        case encounters
        case locked
    }

    fileprivate static let noteIdentifier = "safariAreaNoteCell"
    fileprivate static let objectThumbnailHeight: CGFloat = 26

    fileprivate let container: AppContainer
    fileprivate let slot: Int
    fileprivate var details: SafariAreaDetails?
    fileprivate lazy var daysCell: CatchRateStepperCell = {
        let cell = CatchRateStepperCell(title: "Days in the zone", subtitle: " ", range: 0...SafariObjectPoints.maximumDays)
        cell.subtitleLabel.numberOfLines = 0
        cell.onChange = { [weak self] days in self?.update(.days(days, slot: self?.slot ?? 0)) }
        cell.onValueTapped = { [weak self] in self?.promptNumber(for: self?.daysCell, range: 0...SafariObjectPoints.maximumDays) { days in
            self?.update(.days(days, slot: self?.slot ?? 0))
        } }
        return cell
    }()
    fileprivate lazy var objectCells: [CatchRateStepperCell] = SafariObjectType.allCases.map { type in
        let cell = CatchRateStepperCell(title: type.title, subtitle: " ", range: 0...SafariAreaSetup.maximumObjects)
        cell.subtitleLabel.numberOfLines = 0
        cell.onChange = { [weak self] count in self?.update(.objectCount(count, type: type, slot: self?.slot ?? 0)) }
        cell.onValueTapped = { [weak self, weak cell] in
            guard let self = self, let details = self.details else { return }
            let room = details.maximumObjects - details.objectCount + (details.objectCounts[type] ?? 0)
            self.promptNumber(for: cell, range: 0...room) { count in self.update(.objectCount(count, type: type, slot: self.slot)) }
        }
        return cell
    }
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
    fileprivate lazy var areaButton: UIBarButtonItem = {
        let button = UIBarButtonItem(image: UIImage(systemName: "arrow.left.arrow.right"), menu: nil)
        button.accessibilityLabel = "Change area"
        return button
    }()

    init(container: AppContainer, slot: Int) {
        self.container = container
        self.slot = slot
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.rightBarButtonItems = [areaButton, SafariObjectGuideVC.makeBarButton(container: container, presentingFrom: self)]
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        tableView.register(SafariEncounterCell.self, forCellReuseIdentifier: SafariEncounterCell.reuseIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: SafariAreaVC.noteIdentifier)
        reload()
    }

    fileprivate func reload() {
        guard let details = container.getSafariArea.handle(GetSafariAreaQuery(slot: slot)) else { return }
        self.details = details
        title = details.area.title
        areaButton.menu = makeAreaMenu(current: details.area)
        daysCell.update(value: details.days)
        daysCell.subtitleLabel.text = describeDays(details)
        for (type, cell) in zip(SafariObjectType.allCases, objectCells) {
            cell.update(value: details.objectCounts[type] ?? 0)
            cell.subtitleLabel.attributedText = describeObjects(of: type, in: details, font: cell.subtitleLabel.font)
        }
        timeCell.control.selectedSegmentIndex = SafariTimeOfDay.allCases.firstIndex(of: details.timeOfDay) ?? 0
        methodCell.control.selectedSegmentIndex = SafariEncounterMethod.allCases.firstIndex(of: details.method) ?? 0
        methodCell.subtitleLabel.text = details.method.title
        methodCell.subtitleLabel.isHidden = false
        leadControls.update(lead: details.lead, method: details.method)
        guard tableView.numberOfSections == Section.allCases.count else {
            tableView.reloadData()
            return
        }
        (tableView.headerView(forSection: Section.objects.rawValue) as? SectionHeaderView)?.configure(title: makeObjectsTitle(details))
        UIView.performWithoutAnimation {
            tableView.reloadSections(IndexSet([Section.repelOptions.rawValue, Section.encounters.rawValue, Section.locked.rawValue]), with: .none)
        }
    }

    fileprivate func makeObjectsTitle(_ details: SafariAreaDetails) -> String {
        return "Objects · \(details.objectCount) of \(details.maximumObjects)"
    }

    fileprivate func describeDays(_ details: SafariAreaDetails) -> String {
        let worths = SafariObjectType.allCases.map { "\($0.title) ×\(details.pointsPerObject[$0] ?? 1)" }
        let lines = stride(from: 0, to: worths.count, by: 2).map { worths[$0..<min($0 + 2, worths.count)].joined(separator: " · ") }
        return (["Each object counts as"] + lines).joined(separator: "\n")
    }

    fileprivate func describeObjects(of type: SafariObjectType, in details: SafariAreaDetails, font: UIFont) -> NSAttributedString {
        let points = details.points[type] ?? 0
        let worth = details.pointsPerObject[type] ?? 1
        let next = details.daysUntilNextPoint[type].map { $0 == 1 ? " · ×\(worth + 1) in 1 day" : " · ×\(worth + 1) in \($0) days" } ?? ""
        let text = NSMutableAttributedString(string: "\(points) points\(next)\n")
        text.append(type.makeObjectStrip(height: SafariAreaVC.objectThumbnailHeight, font: font))
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = Spacing.extraSmall
        text.addAttributes([.font: font, .foregroundColor: Color.textTertiary, .paragraphStyle: paragraph], range: NSRange(location: 0, length: text.length))
        return text
    }

    fileprivate func makeAreaMenu(current: SafariArea) -> UIMenu {
        let placed = container.getSafariZone.handle(GetSafariZoneQuery()).slots.map { $0.area }
        return UIMenu(title: "Area in this slot", children: SafariArea.allCases.map { area in
            let isElsewhere = area != current && placed.contains(area)
            return UIAction(title: area.title, subtitle: isElsewhere ? "Swaps places" : nil, state: area == current ? .on : .off) { [weak self] _ in
                guard let self = self else { return }
                self.update(.place(area, slot: self.slot))
            }
        })
    }

    fileprivate func update(_ change: UpdateSafariZoneCommand.Change) {
        container.updateSafariZone.handle(UpdateSafariZoneCommand(change: change))
        reload()
    }

    fileprivate func promptNumber(for cell: CatchRateStepperCell?, range: ClosedRange<Int>, onValue: @escaping (Int) -> Void) {
        guard let cell = cell else { return }
        presentTextInput(title: cell.titleLabel.text ?? "",
                         message: "Enter a number from \(range.lowerBound) to \(range.upperBound).",
                         text: "\(cell.value)",
                         placeholder: "\(cell.value)",
                         keyboardType: .numberPad,
                         isValid: { Int($0).map { range.contains($0) } ?? false }) { value in
            Int(value).map(onValue)
        }
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return details == nil ? 0 : Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let details = details, let section = Section(rawValue: section) else { return 0 }
        switch section {
        case .days: return 1
        case .objects: return objectCells.count
        case .conditions: return 2
        case .lead: return leadControls.cells.count
        case .repelOptions: return details.repelOptions.count
        case .encounters: return max(details.encounters.count, 1) + (paceText == nil ? 0 : 1)
        case .locked: return details.lockedBonuses.count
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard let details = details, let section = Section(rawValue: section) else { return nil }
        switch section {
        case .days: return SectionHeaderView.make(for: tableView, title: "Time")
        case .objects: return SectionHeaderView.make(for: tableView, title: makeObjectsTitle(details))
        case .conditions: return SectionHeaderView.make(for: tableView, title: "Conditions")
        case .lead: return SectionHeaderView.make(for: tableView, title: "Lead Pokémon")
        case .repelOptions: return details.repelOptions.isEmpty ? nil : SectionHeaderView.make(for: tableView, title: "Repel trick levels")
        case .encounters: return SectionHeaderView.make(for: tableView, title: "What shows up")
        case .locked: return details.lockedBonuses.isEmpty ? nil : SectionHeaderView.make(for: tableView, title: "Still locked")
        }
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        switch Section(rawValue: section) {
        case .locked where details?.lockedBonuses.isEmpty ?? true, .repelOptions where details?.repelOptions.isEmpty ?? true:
            return .leastNormalMagnitude
        default:
            return UITableView.automaticDimension
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let details = details, let section = Section(rawValue: indexPath.section) else { return UITableViewCell() }
        switch section {
        case .days:
            return daysCell
        case .objects:
            return objectCells[indexPath.row]
        case .conditions:
            return indexPath.row == 0 ? timeCell : methodCell
        case .lead:
            return leadControls.cells[indexPath.row]
        case .repelOptions:
            return makeRepelOptionCell(at: indexPath, option: details.repelOptions[indexPath.row])
        case .encounters:
            if let pace = paceText {
                guard indexPath.row > 0 else { return makeNoteCell(at: indexPath, text: pace) }
                return makeEncounterCell(at: IndexPath(row: indexPath.row - 1, section: indexPath.section), details: details)
            }
            return makeEncounterCell(at: indexPath, details: details)
        case .locked:
            let cell = tableView.dequeueReusableCell(withIdentifier: SafariEncounterCell.reuseIdentifier, for: indexPath) as! SafariEncounterCell
            cell.configure(locked: details.lockedBonuses[indexPath.row])
            return cell
        }
    }

    fileprivate func makeRepelOptionCell(at indexPath: IndexPath, option: SafariRepelOption) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SafariAreaVC.noteIdentifier, for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = option.title
        content.textProperties.font = UIFont.make(.body, weight: .semibold)
        content.textProperties.color = Color.textPrimary
        content.secondaryText = "Leaves " + option.leftoverText
        content.secondaryTextProperties.font = UIFont.make(.footnote)
        content.secondaryTextProperties.color = Color.textTertiary
        content.textToSecondaryTextVerticalPadding = 2
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.selectionStyle = .default
        cell.accessoryType = option.isSelected ? .checkmark : .none
        cell.tintColor = Color.accent
        cell.accessibilityHint = "Sets the lead to level \(option.level) and turns on Repel."
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard Section(rawValue: indexPath.section) == .repelOptions, let option = details?.repelOptions[indexPath.row] else { return }
        update(.repelTrick(level: option.level))
    }

    fileprivate var paceText: String? {
        guard let details = details, !details.encounters.isEmpty else { return nil }
        return SafariPercentText.describePace(details.relativeSpeed)
    }

    fileprivate func makeEncounterCell(at indexPath: IndexPath, details: SafariAreaDetails) -> UITableViewCell {
        guard details.encounters.indices.contains(indexPath.row) else {
            return makeNoteCell(at: indexPath, text: details.hasWater ? "Nothing to find" : "No water in the \(details.area.title) area")
        }
        let cell = tableView.dequeueReusableCell(withIdentifier: SafariEncounterCell.reuseIdentifier, for: indexPath) as! SafariEncounterCell
        cell.configure(encounter: details.encounters[indexPath.row])
        return cell
    }

    fileprivate func makeNoteCell(at indexPath: IndexPath, text: String) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SafariAreaVC.noteIdentifier, for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = text
        content.textProperties.font = UIFont.make(.subheadline)
        content.textProperties.color = Color.textTertiary
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.selectionStyle = .none
        cell.accessoryType = .none
        cell.accessibilityHint = nil
        return cell
    }
}
