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

    init?(container: AppContainer, saveFileId: SaveFileID) {
        guard let details = container.getSaveFileDetails.handle(GetSaveFileDetailsQuery(saveFileId: saveFileId)) else { return nil }
        self.container = container
        self.saveFileId = saveFileId
        self.details = details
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
        guard let updated = container.getSaveFileDetails.handle(GetSaveFileDetailsQuery(saveFileId: saveFileId)) else {
            navigationController?.popViewController(animated: true)
            return
        }
        details = updated
        progress = container.getSaveFileProgress.handle(GetSaveFileProgressQuery(saveFileId: saveFileId)).flatMap { $0.isEmpty ? nil : $0 }
        title = details.summary.title
        updateFavouriteButton()
        sections = (progress == nil ? [] : [.progress]) + [.living, .caughtHere] + (details.journeys.isEmpty ? [] : [.journeys]) + [.delete]
        tableView.tableHeaderView = makeHeader()
        tableView.reloadData()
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
        if !residents.isEmpty {
            let home = SaveFileHomeView(residents: residents)
            home.heightAnchor.constraint(equalToConstant: SaveFileHomeView.height).isActive = true
            stack.addArrangedSubview(home)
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
        return SaveFileHomeView.Resident(sheet: sheet, ball: CatchPlaybackView.makeBallImage(named: caught.caughtBall))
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
            cell.textLabel?.text = "Move shinies here from their catch page."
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
        let form = SaveFileFormTVC(container: container, editing: details.summary) { [weak self] _ in
            self?.reload()
        }
        present(form.wrapInSheet(), animated: true)
    }
}
