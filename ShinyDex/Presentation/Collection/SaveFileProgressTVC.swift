import UIKit

final class SaveFileProgressTVC: UITableViewController {
    fileprivate let container: AppContainer
    fileprivate let saveFileId: SaveFileID
    fileprivate var progress = SaveFileProgress(stars: [])

    init(container: AppContainer, saveFileId: SaveFileID) {
        self.container = container
        self.saveFileId = saveFileId
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Trainer Card"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        reload()
    }

    fileprivate func reload() {
        guard let progress = container.getSaveFileProgress.handle(GetSaveFileProgressQuery(saveFileId: saveFileId)) else {
            navigationController?.popViewController(animated: true)
            return
        }
        self.progress = progress
        tableView.reloadData()
    }

    // MARK: Table view

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return progress.stars.count
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let view = SectionHeaderView.make(for: tableView, title: "Stars · \(progress.starsText)")
        view?.accessibilityLabel = "Stars, \(progress.spokenStars)"
        return view
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let item = progress.stars[indexPath.row]
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.textLabel?.font = UIFont.make(.body, weight: item.isCompleted ? .semibold : .regular)
        cell.textLabel?.textColor = Color.textPrimary
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.text = item.title
        cell.detailTextLabel?.font = UIFont.make(.footnote)
        cell.detailTextLabel?.textColor = Color.textTertiary
        cell.detailTextLabel?.text = item.subtitle
        cell.imageView?.image = UIImage.makeSymbol(item.isCompleted ? "star.fill" : "star", pointSize: 22)
        cell.imageView?.tintColor = item.isCompleted ? Color.accent : Color.textQuaternary
        cell.accessibilityTraits = item.isCompleted ? [.button, .selected] : .button
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let star = progress.stars[indexPath.row]
        let picker = StarDateVC.makeNavigationController(star: star) { [weak self] choice in
            self?.save(choice, for: star)
        }
        present(picker, animated: true)
    }

    fileprivate func save(_ choice: StarDateChoice, for star: SaveFileProgress.Item) {
        let command: SetSaveFileMilestoneCommand
        switch choice {
        case .earned(let date):
            command = SetSaveFileMilestoneCommand(saveFileId: saveFileId, milestoneId: star.id, isCompleted: true, completedDate: date)
        case .removed:
            command = SetSaveFileMilestoneCommand(saveFileId: saveFileId, milestoneId: star.id, isCompleted: false, completedDate: nil)
        }
        container.setSaveFileMilestone.handle(command)
        Haptics.tap()
        reload()
    }
}
