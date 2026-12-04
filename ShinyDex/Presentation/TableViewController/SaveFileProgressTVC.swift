import UIKit

final class SaveFileProgressTVC: UITableViewController {
    fileprivate struct Section {
        let kind: MilestoneSection
        let title: String
        let items: [SaveFileProgress.Item]
    }

    fileprivate let container: AppContainer
    fileprivate let saveFileId: SaveFileID
    fileprivate let initialSection: MilestoneSection
    fileprivate var sections = [Section]()
    fileprivate var hasScrolledToInitialSection = false

    init(container: AppContainer, saveFileId: SaveFileID, initialSection: MilestoneSection) {
        self.container = container
        self.saveFileId = saveFileId
        self.initialSection = initialSection
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Progress"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        scrollToInitialSection()
    }

    fileprivate func scrollToInitialSection() {
        guard !hasScrolledToInitialSection, let index = sections.firstIndex(where: { $0.kind == initialSection }), index > 0 else { return }
        hasScrolledToInitialSection = true
        tableView.scrollToRow(at: IndexPath(row: 0, section: index), at: .top, animated: true)
    }

    fileprivate func reload() {
        guard let progress = container.getSaveFileProgress.handle(GetSaveFileProgressQuery(saveFileId: saveFileId)) else {
            navigationController?.popViewController(animated: true)
            return
        }
        sections = progress.sections.map { section in
            Section(kind: section.kind, title: "\(section.kind.title) · \(SaveFileProgress.formatCount(section.completedCount, of: section.items.count))", items: section.items)
        }
        if !progress.stars.isEmpty {
            sections.append(Section(kind: .trainerCard, title: "\(MilestoneSection.trainerCard.title) · \(progress.starsText)", items: progress.stars))
        }
        tableView.reloadData()
    }

    // MARK: Table view

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].items.count
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let view = SectionHeaderView.make(for: tableView, title: sections[section].title)
        view?.accessibilityLabel = sections[section].kind == .trainerCard ? MilestoneSection.trainerCard.title : nil
        return view
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let item = sections[indexPath.section].items[indexPath.row]
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.textLabel?.font = UIFont.make(.body, weight: item.isCompleted ? .semibold : .regular)
        cell.textLabel?.textColor = Color.textPrimary
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.text = item.title
        cell.detailTextLabel?.font = UIFont.make(.footnote)
        cell.detailTextLabel?.textColor = Color.textTertiary
        cell.detailTextLabel?.text = item.subtitle
        let checkmark = UIImage.makeSymbol(item.isCompleted ? "checkmark.circle.fill" : "circle", pointSize: 22)
        if let badge = item.makeBadgeImage() {
            cell.imageView?.image = badge
            let checkmarkView = UIImageView(image: checkmark)
            checkmarkView.tintColor = item.isCompleted ? Color.accent : Color.textQuaternary
            cell.accessoryView = checkmarkView
        }
        else {
            cell.imageView?.image = checkmark
            cell.imageView?.tintColor = item.isCompleted ? Color.accent : Color.textQuaternary
        }
        cell.accessibilityTraits = item.isCompleted ? [.button, .selected] : .button
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = sections[indexPath.section].items[indexPath.row]
        container.setSaveFileMilestone.handle(SetSaveFileMilestoneCommand(saveFileId: saveFileId, milestoneId: item.id, isCompleted: !item.isCompleted))
        Haptics.tap()
        reload()
    }
}
