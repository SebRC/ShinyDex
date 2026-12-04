import UIKit

final class GameCollectionTVC: UITableViewController {
    fileprivate struct Section {
        let title: String
        let saveFiles: [SaveFileSummary]
        let isFavourites: Bool
    }

    fileprivate let container: AppContainer
    fileprivate var collection = GameCollection(favourites: [], ownedGames: [])
    fileprivate var sections = [Section]()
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
        sections = makeSections()
        tableView.reloadData()
        updateEmptyState()
    }

    fileprivate func makeSections() -> [Section] {
        let favourites = collection.favourites.isEmpty ? [] : [Section(title: "Favourites", saveFiles: collection.favourites, isFavourites: true)]
        let games = collection.ownedGames.compactMap { owned -> Section? in
            let others = owned.saveFiles.filter { !$0.isFavourite }
            return others.isEmpty ? nil : Section(title: owned.game.displayName, saveFiles: others, isFavourites: false)
        }
        return favourites + games
    }

    fileprivate func findSaveFile(at indexPath: IndexPath) -> SaveFileSummary {
        return sections[indexPath.section].saveFiles[indexPath.row]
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
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].saveFiles.count
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return SectionHeaderView.make(for: tableView, title: sections[section].title)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        return SaveFileCell.make(for: findSaveFile(at: indexPath), showsGame: sections[indexPath.section].isFavourites)
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let detail = SaveFileTVC(container: container, saveFileId: findSaveFile(at: indexPath).id) else { return }
        navigationController?.pushViewController(detail, animated: true)
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let saveFile = findSaveFile(at: indexPath)
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, done in
            self?.confirmDelete(saveFile, completion: done)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }

    override func tableView(_ tableView: UITableView, leadingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let saveFile = findSaveFile(at: indexPath)
        let action = UIContextualAction(style: .normal, title: saveFile.isFavourite ? "Unfavourite" : "Favourite") { [weak self] _, _, done in
            guard let self = self else { return }
            self.container.setSaveFileFavourite.handle(SetSaveFileFavouriteCommand(saveFileId: saveFile.id, isFavourite: !saveFile.isFavourite))
            Haptics.tap()
            done(true)
            self.reload()
        }
        action.image = UIImage(systemName: saveFile.isFavourite ? "star.slash" : "star")
        action.backgroundColor = Color.accent
        return UISwipeActionsConfiguration(actions: [action])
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
    static func make(for saveFile: SaveFileSummary, showsGame: Bool = false) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.textLabel?.text = saveFile.title
        cell.textLabel?.font = UIFont.make(.body, weight: .semibold)
        cell.textLabel?.textColor = Color.textPrimary
        let game = showsGame && saveFile.title != saveFile.game.displayName ? saveFile.game.displayName : nil
        cell.detailTextLabel?.text = [game, saveFile.trainerLine, saveFile.livingText].compactMap { $0 }.joined(separator: " · ")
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
