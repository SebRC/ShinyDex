import UIKit

final class SaveFileTVC: UITableViewController {
    fileprivate enum Section {
        case progress
        case living
        case caughtHere
        case journeys
        case delete
    }

    fileprivate let container: AppContainer
    fileprivate let saveFileId: SaveFileID
    fileprivate var details: SaveFileDetails
    fileprivate var progress: SaveFileProgress?
    fileprivate var sections = [Section]()
    fileprivate let favouriteButton = UIBarButtonItem()
    fileprivate var home: SaveFileHomeView?
    fileprivate var arrivingCatchId: CatchID?

    init?(container: AppContainer, saveFileId: SaveFileID, arrivingCatchId: CatchID? = nil) {
        guard let details = container.getSaveFileDetails.handle(GetSaveFileDetailsQuery(saveFileId: saveFileId)) else { return nil }
        self.container = container
        self.saveFileId = saveFileId
        self.details = details
        self.arrivingCatchId = arrivingCatchId
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        let editButton = UIBarButtonItem(image: UIImage(systemName: "pencil"), style: .plain, target: self, action: #selector(editPressed))
        editButton.accessibilityLabel = "Edit save file"
        favouriteButton.target = self
        favouriteButton.action = #selector(favouritePressed)
        navigationItem.rightBarButtonItems = [editButton, favouriteButton]
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.register(CatchCell.self, forCellReuseIdentifier: CatchCell.reuseIdentifier)
        tableView.register(SaveFileProgressCell.self, forCellReuseIdentifier: SaveFileProgressCell.reuseIdentifier)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    fileprivate func reload() {
        guard refreshContent() else {
            navigationController?.popViewController(animated: true)
            return
        }
        tableView.tableHeaderView = makeHeader()
        arrivingCatchId = nil
    }

    fileprivate func refreshContent() -> Bool {
        guard let updated = container.getSaveFileDetails.handle(GetSaveFileDetailsQuery(saveFileId: saveFileId)) else { return false }
        details = updated
        progress = container.getSaveFileProgress.handle(GetSaveFileProgressQuery(saveFileId: saveFileId)).flatMap { $0.isEmpty ? nil : $0 }
        title = details.summary.title
        updateFavouriteButton()
        sections = (progress == nil ? [] : [.progress]) + [.living, .caughtHere] + (details.journeys.isEmpty ? [] : [.journeys]) + [.delete]
        tableView.reloadData()
        return true
    }

    fileprivate func makeHeader() -> UIView {
        let summary = details.summary
        let cover = UIImageView(image: summary.game.icon)
        cover.contentMode = .scaleAspectFit
        cover.layer.magnificationFilter = .nearest
        let titleLabel = UILabel(style: .title3, weight: .bold, color: Color.textPrimary)
        titleLabel.text = summary.title
        let gameLabel = UILabel(style: .subheadline, weight: .semibold, color: Color.accent)
        gameLabel.text = summary.game.displayName
        let trainerLabel = UILabel(style: .footnote, color: Color.textSecondary, lines: 0)
        trainerLabel.text = summary.trainerLine ?? "No trainer details yet"
        let text = UIStackView(arrangedSubviews: [titleLabel, gameLabel, trainerLabel])
        text.axis = .vertical
        text.spacing = Spacing.extraSmall
        let row = UIStackView(arrangedSubviews: [cover, text])
        row.spacing = Spacing.medium
        row.alignment = .center
        let stack = UIStackView(arrangedSubviews: [row])
        stack.axis = .vertical
        stack.spacing = Spacing.medium
        let residents = summary.game.hasOverworldSprites ? details.living.compactMap(makeResident) : []
        home = nil
        if !residents.isEmpty {
            let scene = LivesHereScene(ground: details.ground, weather: details.weather, timeOfDay: details.timeOfDay)
            let home = SaveFileHomeView(residents: residents, scene: scene, arrivingId: arrivingCatchId)
            home.heightAnchor.constraint(equalToConstant: SaveFileHomeView.height).isActive = true
            home.onMove = { [weak self] catchId in
                self?.showMoveChoices(for: catchId)
            }
            stack.addArrangedSubview(home)
            self.home = home
        }
        let header = UIView()
        header.addAutoLayoutSubviews(stack)
        NSLayoutConstraint.activate([
            cover.widthAnchor.constraint(equalToConstant: Games.iconSide),
            cover.heightAnchor.constraint(equalToConstant: Games.iconSide),
            stack.topAnchor.constraint(equalTo: header.topAnchor, constant: Spacing.medium),
            stack.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: Spacing.screenMargin),
            stack.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -Spacing.screenMargin),
            stack.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -Spacing.small)
        ])
        let width = tableView.bounds.width > 0 ? tableView.bounds.width : UIScreen.main.bounds.width
        header.frame = CGRect(x: 0, y: 0, width: width, height: 0)
        header.frame.size.height = header.systemLayoutSizeFitting(CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
                                                                  withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        return header
    }

    fileprivate func makeResident(from caught: CatchSummary) -> SaveFileHomeView.Resident? {
        guard let sheet = OverworldSprites.makeCompanionSheet(number: caught.number, formId: caught.formId, gender: caught.gender) else { return nil }
        return SaveFileHomeView.Resident(id: caught.id, sheet: sheet, ball: CatchPlaybackView.makeBallImage(named: caught.caughtBall),
                                         traits: details.residentTraits[caught.id])
    }

    // MARK: Moving

    fileprivate func findLiving(_ catchId: CatchID) -> CatchSummary? {
        return details.living.first { $0.id == catchId }
    }

    fileprivate func showMoveChoices(for catchId: CatchID) {
        guard let caught = findLiving(catchId) else { return }
        let name = caught.nickname ?? caught.pokemonName
        let choices = details.moveChoices[catchId] ?? []
        guard !choices.isEmpty else {
            let alert = UIAlertController(title: "Nowhere to Move \(name)",
                                          message: "\(name) can only move to save files of games its generation can reach. Add one to your collection first.",
                                          preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .cancel))
            present(alert, animated: true)
            return
        }
        let sheet = UIAlertController(title: "Move \(name)", message: "It keeps where it was caught and its history.", preferredStyle: .actionSheet)
        for choice in choices {
            sheet.addAction(UIAlertAction(title: choice.titleWithGame, style: .default) { [weak self] _ in
                self?.move(catchId, to: choice)
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = home ?? view
        present(sheet, animated: true)
    }

    fileprivate func makeMoveMenu(for caught: CatchSummary) -> UIMenu {
        let choices = details.moveChoices[caught.id] ?? []
        let moves = choices.map { choice in
            UIAction(title: choice.titleWithGame, image: choice.game.icon) { [weak self] _ in
                self?.move(caught.id, to: choice)
            }
        }
        return UIMenu(title: "Move To", image: UIImage(systemName: "arrow.left.arrow.right"), children: moves)
    }

    fileprivate func move(_ catchId: CatchID, to destination: SaveFileSummary) {
        container.moveCatch.handle(MoveCatchCommand(catchId: catchId, saveFileId: destination.id))
        Haptics.playSuccess()
        AchievementAnnouncer.announceNewUnlocks(using: container)
        _ = refreshContent()
        let openDestination = { [weak self] in
            guard let self = self, let destinationVC = SaveFileTVC(container: self.container, saveFileId: destination.id, arrivingCatchId: catchId) else { return }
            self.navigationController?.pushViewController(destinationVC, animated: true)
        }
        guard let home = home else {
            openDestination()
            return
        }
        tableView.setContentOffset(CGPoint(x: 0, y: -tableView.adjustedContentInset.top), animated: true)
        home.walkOut(catchId, completion: openDestination)
    }

    // MARK: Table view

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch sections[section] {
        case .progress: return 1
        case .living: return max(details.living.count, 1)
        case .caughtHere: return max(details.caughtHere.count, 1)
        case .journeys: return details.journeys.count
        case .delete: return 1
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch sections[section] {
        case .progress: return SectionHeaderView.make(for: tableView, title: "Progress")
        case .living: return SectionHeaderView.make(for: tableView, title: "Lives here")
        case .caughtHere: return SectionHeaderView.make(for: tableView, title: "Caught here")
        case .journeys: return SectionHeaderView.make(for: tableView, title: "Journeys")
        case .delete: return nil
        }
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return findCatch(at: indexPath) == nil ? UITableView.automaticDimension : CatchCell.height
    }

    fileprivate func findCatch(at indexPath: IndexPath) -> CatchSummary? {
        switch sections[indexPath.section] {
        case .living: return details.living.indices.contains(indexPath.row) ? details.living[indexPath.row] : nil
        case .caughtHere: return details.caughtHere.indices.contains(indexPath.row) ? details.caughtHere[indexPath.row] : nil
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if let caught = findCatch(at: indexPath) {
            let cell = tableView.dequeueReusableCell(withIdentifier: CatchCell.reuseIdentifier, for: indexPath) as! CatchCell
            let details = [caught.game.displayName, caught.formattedCaughtDate].compactMap { $0 }
            cell.configure(pokemonName: caught.pokemonName, formId: caught.formId, title: caught.nickname ?? caught.speciesTitle,
                           subtitle: details.joined(separator: " · "), ball: caught.caughtBall)
            return cell
        }
        if sections[indexPath.section] == .progress, let progress = progress {
            let cell = tableView.dequeueReusableCell(withIdentifier: SaveFileProgressCell.reuseIdentifier, for: indexPath) as! SaveFileProgressCell
            cell.configure(progress: progress) { [weak self] section in
                self?.openProgress(at: section)
            }
            return cell
        }
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.textLabel?.font = UIFont.make(.body)
        cell.textLabel?.numberOfLines = 0
        switch sections[indexPath.section] {
        case .progress:
            break
        case .living:
            cell.textLabel?.text = "Move shinies here from another save file or their catch page."
            cell.textLabel?.textColor = Color.textTertiary
            cell.selectionStyle = .none
        case .caughtHere:
            cell.textLabel?.text = "Pick this save file as where a \(details.summary.game.displayName) shiny was caught on its catch page."
            cell.textLabel?.textColor = Color.textTertiary
            cell.selectionStyle = .none
        case .journeys:
            cell.textLabel?.text = details.journeys[indexPath.row].name
            cell.textLabel?.textColor = Color.textPrimary
            cell.accessoryType = .disclosureIndicator
        case .delete:
            cell.textLabel?.text = "Delete Save File"
            cell.textLabel?.textColor = Color.danger
            cell.textLabel?.textAlignment = .center
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if let caught = findCatch(at: indexPath) {
            guard let detail = CatchDetailTVC(container: container, catchId: caught.id) else { return }
            navigationController?.pushViewController(detail, animated: true)
            return
        }
        switch sections[indexPath.section] {
        case .journeys:
            guard let journey = JourneyDetailTVC(container: container, journeyId: details.journeys[indexPath.row].id) else { return }
            navigationController?.pushViewController(journey, animated: true)
        case .delete:
            SaveFileDeletion.confirm(details.summary, container: container, from: self) { [weak self] didDelete in
                if didDelete {
                    self?.navigationController?.popViewController(animated: true)
                }
            }
        default:
            break
        }
    }

    override func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        guard sections[indexPath.section] == .living, let caught = findCatch(at: indexPath), details.moveChoices[caught.id]?.isEmpty == false else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            self?.makeMoveMenu(for: caught)
        }
    }

    fileprivate func openProgress(at section: MilestoneSection) {
        navigationController?.pushViewController(SaveFileProgressTVC(container: container, saveFileId: saveFileId, initialSection: section), animated: true)
    }

    fileprivate func updateFavouriteButton() {
        let isFavourite = details.summary.isFavourite
        favouriteButton.image = UIImage(systemName: isFavourite ? "star.fill" : "star")
        favouriteButton.accessibilityLabel = isFavourite ? "Remove from favourites" : "Add to favourites"
    }

    @objc fileprivate func favouritePressed() {
        container.setSaveFileFavourite.handle(SetSaveFileFavouriteCommand(saveFileId: saveFileId, isFavourite: !details.summary.isFavourite))
        Haptics.tap()
        guard let updated = container.getSaveFileDetails.handle(GetSaveFileDetailsQuery(saveFileId: saveFileId)) else { return }
        details = updated
        updateFavouriteButton()
    }

    @objc fileprivate func editPressed() {
        let form = SaveFileFormTVC(container: container, editing: details.summary,
                                   livesHereGround: details.summary.game.hasOverworldSprites ? details.ground : nil,
                                   livesHereWeather: details.summary.game.hasOverworldSprites ? details.weather : nil,
                                   livesHereTimeOfDay: details.summary.game.hasOverworldSprites ? details.timeOfDay : nil) { [weak self] _ in
            self?.reload()
        }
        present(form.wrapInSheet(), animated: true)
    }
}
