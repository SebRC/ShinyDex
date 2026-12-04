import UIKit

final class GameCollectionTVC: UITableViewController {
    fileprivate let container: AppContainer
    fileprivate var collection = GameCollection(ownedGames: [])
    fileprivate let emptyLabel = UILabel(style: .body, color: Color.textTertiary, lines: 0)

    init(container: AppContainer) {
        self.container = container
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Game Collection"
        navigationItem.largeTitleDisplayMode = .always
        let addButton = UIBarButtonItem(image: UIImage(systemName: "plus"), style: .plain, target: self, action: #selector(addPressed))
        addButton.accessibilityLabel = "Add save file"
        navigationItem.rightBarButtonItem = addButton
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        emptyLabel.text = "Add the games you own. Each copy can be its own save file with your trainer name, ID and language, so your shinies can remember which file they came from and where they live now."
        emptyLabel.textAlignment = .center
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    fileprivate func reload() {
        collection = container.getGameCollection.handle(GetGameCollectionQuery())
        tableView.reloadData()
        updateEmptyState()
    }

    fileprivate func updateEmptyState() {
        guard collection.ownedGames.isEmpty else {
            tableView.backgroundView = nil
            return
        }
        let background = UIView()
        background.addAutoLayoutSubviews(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.centerYAnchor.constraint(equalTo: background.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: Spacing.extraLarge),
            emptyLabel.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -Spacing.extraLarge)
        ])
        tableView.backgroundView = background
    }

    // MARK: Table view

    override func numberOfSections(in tableView: UITableView) -> Int {
        return collection.ownedGames.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return collection.ownedGames[section].saveFiles.count
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return SectionHeaderView.make(for: tableView, title: collection.ownedGames[section].game.displayName)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let saveFile = collection.ownedGames[indexPath.section].saveFiles[indexPath.row]
        return SaveFileCell.make(for: saveFile)
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let saveFile = collection.ownedGames[indexPath.section].saveFiles[indexPath.row]
        guard let detail = SaveFileTVC(container: container, saveFileId: saveFile.id) else { return }
        navigationController?.pushViewController(detail, animated: true)
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let saveFile = collection.ownedGames[indexPath.section].saveFiles[indexPath.row]
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, done in
            self?.confirmDelete(saveFile, completion: done)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }

    fileprivate func confirmDelete(_ saveFile: SaveFileSummary, completion: @escaping (Bool) -> Void) {
        SaveFileDeletion.confirm(saveFile, container: container, from: self) { [weak self] didDelete in
            completion(didDelete)
            if didDelete {
                self?.reload()
            }
        }
    }

    @objc fileprivate func addPressed() {
        let form = SaveFileFormTVC(container: container) { [weak self] id in
            guard let self = self else { return }
            self.reload()
            guard let detail = SaveFileTVC(container: self.container, saveFileId: id) else { return }
            self.navigationController?.pushViewController(detail, animated: true)
        }
        present(form.wrapInSheet(), animated: true)
    }
}

enum SaveFileCell {
    static func make(for saveFile: SaveFileSummary) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.textLabel?.text = saveFile.title
        cell.textLabel?.font = UIFont.make(.body, weight: .semibold)
        cell.textLabel?.textColor = Color.textPrimary
        cell.detailTextLabel?.text = [saveFile.trainerLine, saveFile.livingText].compactMap { $0 }.joined(separator: " · ")
        cell.detailTextLabel?.font = UIFont.make(.footnote)
        cell.detailTextLabel?.textColor = Color.textSecondary
        cell.detailTextLabel?.numberOfLines = 0
        cell.imageView?.image = saveFile.game.coverImage
        cell.imageView?.layer.magnificationFilter = .nearest
        cell.accessoryType = .disclosureIndicator
        return cell
    }
}

enum SaveFileDeletion {
    static func confirm(_ saveFile: SaveFileSummary, container: AppContainer, from presenter: UIViewController, onFinish: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "Delete \(saveFile.title)?",
                                      message: "Your catches stay, but forget that they came from or live in this save file.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in onFinish(false) })
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { _ in
            container.deleteSaveFile.handle(DeleteSaveFileCommand(saveFileId: saveFile.id))
            onFinish(true)
        })
        alert.view.tintColor = Color.accent
        presenter.present(alert, animated: true)
    }
}
