import UIKit

class CatchDetailTVC: UITableViewController {
    static let rowIconSide: CGFloat = 30
    fileprivate enum Section: Int, CaseIterable {
        case hero
        case stats
        case about
        case battle
        case details
        case evolution
        case delete
    }

    fileprivate enum TraitRow {
        case caughtAs
        case form
        case nickname
        case gender
        case nature
        case ability
        case moves
        case stats
        case readiness
        case training
    }

    fileprivate enum Field {
        case ball
        case game
        case method
        case encounters
        case caughtDate
        case phases
        case livesIn
    }

    fileprivate struct Row {
        let field: Field
        let title: String
        let value: String
        let image: UIImage?
        var isSymbol = false
    }

    fileprivate let container: AppContainer
    fileprivate let catchId: CatchID
    fileprivate var details: CatchDetails
    fileprivate var caught: CatchSummary {
        return details.summary
    }
    fileprivate lazy var ballGrid = BallGrid(container: container)
    fileprivate var aboutRows = [TraitRow]()
    fileprivate var battleRows = [TraitRow]()
    fileprivate var canEvolve = false
    fileprivate var battler: BattlerSummary?
    fileprivate var trainingPlan: TrainingPlanDetails?
    fileprivate var whereabouts: CatchWhereabouts?
    fileprivate let cellIdentifier = "catchDetailCell"
    fileprivate var rows = [Row]()
    fileprivate var positionText: String?
    fileprivate var hasAppeared = false

    init?(container: AppContainer, catchId: CatchID) {
        guard let details = container.getCatchDetails.handle(GetCatchDetailsQuery(catchId: catchId)) else { return nil }
        self.container = container
        self.catchId = catchId
        self.details = details
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = caught.isFailed ? "\(caught.pokemonName) (got away)" : caught.pokemonName
        navigationItem.largeTitleDisplayMode = .never
        let evolutionTreeButton = UIBarButtonItem(image: UIImage(systemName: "point.3.connected.trianglepath.dotted"), style: .plain, target: self, action: #selector(evolutionTreePressed))
        evolutionTreeButton.accessibilityLabel = "Evolution tree"
        navigationItem.rightBarButtonItems = [evolutionTreeButton]
        if CatchPlaybackVC.canPlay(caught) {
            let playButton = UIBarButtonItem(image: UIImage(systemName: "play.circle"), style: .plain, target: self, action: #selector(playPressed))
            playButton.accessibilityLabel = "Play catch"
            navigationItem.rightBarButtonItems?.insert(playButton, at: 0)
        }
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
        tableView.register(CatchHeroCell.self, forCellReuseIdentifier: CatchHeroCell.reuseIdentifier)
        tableView.register(CatchStatsCell.self, forCellReuseIdentifier: CatchStatsCell.reuseIdentifier)
        reloadRows()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !hasAppeared && !UIAccessibility.isReduceMotionEnabled {
            let heroCell = tableView.cellForRow(at: IndexPath(row: 0, section: Section.hero.rawValue)) as? CatchHeroCell
            heroCell?.playSpriteAnimationOnce()
        }
        hasAppeared = true
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if (isMovingToParent == false) {
            reloadRows()
        }
    }

    @objc fileprivate func evolutionTreePressed() {
        navigationController?.pushViewController(EvolutionTreeVC(container: container, number: caught.number), animated: true)
    }

    @objc fileprivate func playPressed() {
        guard let playbackVC = CatchPlaybackVC(container: container, catchId: catchId) else { return }
        present(playbackVC.wrapInSheet(), animated: true)
    }

    fileprivate func reloadRows() {
        if let updated = container.getCatchDetails.handle(GetCatchDetailsQuery(catchId: catchId)) {
            details = updated
        }
        whereabouts = container.getCatchWhereabouts.handle(GetCatchWhereaboutsQuery(catchId: catchId))
        let gameIcon = caught.game.makeIcon(side: CatchDetailTVC.rowIconSide)
        rows = [
            Row(field: .ball, title: "Ball", value: caught.ballName, image: UIImage(named: caught.caughtBall)),
            Row(field: .game, title: "Game", value: makeGameValue(), image: gameIcon),
            Row(field: .method, title: "Method", value: caught.huntMethod.rawValue, image: PixelArt.makeCenteredImage(named: caught.huntMethod.rawValue)),
            Row(field: .encounters, title: "Encounters", value: caught.encounters.grouped, image: UIImage.makeSymbol("number", pointSize: 18, weight: .medium), isSymbol: true),
            Row(field: .caughtDate, title: caught.isFailed ? "Found" : "Caught", value: caught.formattedCaughtDate ?? "Unknown", image: UIImage.makeSymbol("calendar", pointSize: 18, weight: .medium), isSymbol: true)
        ]
        rows.append(Row(field: .phases, title: "Phases", value: details.phaseCount == 0 ? "None" : "\(details.phaseCount)",
                        image: UIImage.makeSymbol("arrow.triangle.branch", pointSize: 18, weight: .medium), isSymbol: true))
        rows.insert(contentsOf: makeSaveFileRows(), at: 2)
        if (caught.isFailed) {
            rows.removeAll { $0.field == .ball }
        }
        aboutRows = caught.isFailed ? [] : ([TraitRow.caughtAs, .form, .nickname, .gender].filter { row in
            switch row {
            case .caughtAs: return !details.earlierStages.isEmpty
            case .form: return details.formChoices != nil
            default: return true
            }
        })
        battler = container.rankBattlers.handle(GetBattlerQuery(catchId: catchId))
        trainingPlan = caught.isFailed || !IndividualValues.isUsed(in: caught.game) ? nil : container.getTrainingPlan.handle(GetTrainingPlanQuery(catchId: catchId))
        battleRows = caught.isFailed ? [] : ([TraitRow.nature, .ability, .moves, .stats, .readiness, .training].filter { row in
            switch row {
            case .ability: return details.ability != nil
            case .readiness: return battler != nil
            case .training: return trainingPlan != nil
            default: return true
            }
        })
        canEvolve = !caught.isFailed && !details.evolutionTargets.isEmpty
        title = caught.isFailed ? "\(caught.pokemonName) (got away)" : caught.pokemonName
        if let position = details.position {
            positionText = "Catch \(position + 1) of \(details.speciesCatchCount)"
        }
        else {
            positionText = nil
        }
        tableView.reloadData()
    }

    fileprivate func save(_ change: UpdateCatchCommand.Change) {
        try? container.updateCatch.handle(UpdateCatchCommand(catchId: catchId, change: change))
        reloadRows()
        AchievementAnnouncer.announceNewUnlocks(using: container)
    }

    // MARK: Odds and luck

    fileprivate var luckText: String? {
        return details.chanceOfFindingSooner.map(CatchLuckText.describe)
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .details: return rows.count
        case .about: return aboutRows.count
        case .battle: return battleRows.count
        case .evolution: return canEvolve ? 1 : 0
        default: return 1
        }
    }


    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return SectionHeaderView.make(for: tableView, title: makeHeaderTitle(for: section))
    }

    fileprivate func makeHeaderTitle(for section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .details: return "Details"
        case .about: return aboutRows.isEmpty ? nil : "About"
        case .battle: return battleRows.isEmpty ? nil : "Battle"
        case .evolution: return canEvolve ? "Evolution" : nil
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        switch Section(rawValue: section)! {
        case .details: return UITableView.automaticDimension
        case .about: return aboutRows.isEmpty ? 4 : UITableView.automaticDimension
        case .battle: return battleRows.isEmpty ? 4 : UITableView.automaticDimension
        case .evolution: return canEvolve ? UITableView.automaticDimension : 4
        case .delete: return 24
        default: return 4
        }
    }

    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        return 4
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section)! {
        case .hero:
            let cell = tableView.dequeueReusableCell(withIdentifier: CatchHeroCell.reuseIdentifier, for: indexPath) as! CatchHeroCell
            let verb = caught.isFailed ? "Found" : "Caught"
            cell.configure(pokemonName: caught.speciesTitle,
                           spriteAssetName: caught.spriteAssetName,
                           nickname: caught.nickname,
                           gender: details.gender.value,
                           dateText: caught.formattedCaughtDate.map { "\(verb) \($0)" } ?? "Logged before catch history",
                           positionText: positionText,
                           isFailed: caught.isFailed,
                           follower: OverworldSprites.makeCompanionSheet(number: caught.number, formId: caught.formId, gender: details.gender.value))
            return cell
        case .stats:
            let cell = tableView.dequeueReusableCell(withIdentifier: CatchStatsCell.reuseIdentifier, for: indexPath) as! CatchStatsCell
            cell.configure(encounters: caught.encounters.grouped, odds: details.odds.map { "1/\($0.grouped)" } ?? "Varies", luck: luckText)
            return cell
        case .about:
            return makeTraitCell(for: aboutRows[indexPath.row])
        case .battle:
            return makeTraitCell(for: battleRows[indexPath.row])
        case .evolution:
            return makeEvolveCell()
        case .details:
            return makeDetailCell(for: rows[indexPath.row])
        case .delete:
            return makeDeleteCell()
        }
    }

    fileprivate func makeDeleteCell() -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        let selectedBackground = UIView()
        selectedBackground.backgroundColor = Color.surfaceRaised
        cell.selectedBackgroundView = selectedBackground
        cell.textLabel?.text = caught.isFailed ? "Delete Entry" : "Delete Catch"
        cell.textLabel?.textColor = Color.danger
        cell.textLabel?.textAlignment = .center
        cell.textLabel?.font = UIFont.make(.body, weight: .semibold)
        cell.accessibilityTraits = .button
        return cell
    }

    fileprivate func confirmDelete() {
        presentDeleteCatchConfirmation(for: caught) { [weak self] in
            guard let self = self else { return }
            self.container.deleteCatch.handle(DeleteCatchCommand(catchId: self.catchId))
            self.navigationController?.popViewController(animated: true)
        }
    }

    fileprivate func makeTraitCell(for row: TraitRow) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        let selectedBackground = UIView()
        selectedBackground.backgroundColor = Color.surfaceRaised
        cell.selectedBackgroundView = selectedBackground
        cell.textLabel?.textColor = Color.textPrimary
        cell.detailTextLabel?.textColor = Color.textTertiary
        cell.accessoryType = .disclosureIndicator
        let symbol: String
        switch row {
        case .caughtAs:
            cell.textLabel?.text = "Caught As"
            cell.detailTextLabel?.text = details.evolvedFromName ?? caught.pokemonName
            symbol = "arrow.uturn.backward.circle.fill"
        case .form:
            cell.textLabel?.text = "Form"
            cell.detailTextLabel?.text = details.formChoices?.findName(of: caught.formId)
            symbol = "square.stack.3d.up.fill"
        case .nickname:
            cell.textLabel?.text = "Nickname"
            cell.detailTextLabel?.text = caught.nickname ?? "None"
            symbol = "tag.fill"
        case .gender:
            cell.textLabel?.text = "Gender"
            if let gender = details.gender.value {
                cell.detailTextLabel?.attributedText = gender.makeColoredLabel(font: cell.detailTextLabel?.font ?? UIFont.make(.body), nameColor: Color.textTertiary)
            }
            else {
                cell.detailTextLabel?.text = "Unknown"
            }
            if details.gender.isFixed {
                cell.accessoryType = .none
                cell.selectionStyle = .none
                cell.accessibilityHint = "\(caught.pokemonName) is always \(details.gender.value?.name.lowercased() ?? "")"
            }
            symbol = "person.fill"
        case .nature:
            cell.textLabel?.text = "Nature"
            cell.detailTextLabel?.text = caught.nature.map { "\($0.name) · \($0.effectSummary)" } ?? "Unknown"
            symbol = "leaf.fill"
        case .ability:
            cell.textLabel?.text = "Ability"
            cell.detailTextLabel?.text = details.ability?.name ?? "Unknown"
            symbol = "sparkles"
            if details.ability?.isFixed == true {
                cell.accessoryType = .none
                cell.selectionStyle = .none
                cell.accessibilityHint = "\(caught.pokemonName) can only have this ability in \(caught.game.displayName)"
            }
        case .moves:
            cell.textLabel?.text = "Moves"
            cell.detailTextLabel?.text = details.moves.first.map { first in details.moves.count > 1 ? "\(first.name) +\(details.moves.count - 1)" : first.name } ?? "None"
            symbol = "list.bullet"
        case .stats:
            cell.textLabel?.text = "Stats"
            cell.detailTextLabel?.attributedText = makeStatsSummary(textColor: Color.textTertiary)
            symbol = "chart.bar.fill"
        case .readiness:
            cell.textLabel?.text = "Readiness"
            cell.detailTextLabel?.text = battler.map { "\($0.readiness)/100" }
            symbol = "chart.bar.doc.horizontal.fill"
        case .training:
            cell.textLabel?.text = "Training Plan"
            cell.detailTextLabel?.text = trainingPlan.map(CatchDetailTVC.formatTrainingStatus)
            symbol = "list.bullet.clipboard.fill"
        }
        cell.imageView?.image = UIImage.makeSymbol(symbol, pointSize: 18, weight: .medium)?.padded(to: CGSize(width: 30, height: 30))
        cell.imageView?.tintColor = Color.accent
        return cell
    }

    fileprivate static func formatTrainingStatus(_ plan: TrainingPlanDetails) -> String {
        if plan.isComplete {
            return "Done"
        }
        return plan.remaining > 0 ? "\(plan.remaining) EVs left" : "\(plan.excess) EVs to move"
    }

    fileprivate func makeStatsSummary(textColor: UIColor) -> NSAttributedString {
        let showsIVValues = !caught.ivs.isEmpty && caught.ivs.perfectCount == 0
        var parts = [NSAttributedString]()
        if let level = caught.level {
            parts.append(NSAttributedString(string: "Lv. \(level)", attributes: [.foregroundColor: textColor]))
        }
        if (showsIVValues) {
            parts.append(caught.ivs.makeColoredSummary(unknownColor: textColor, separator: "/"))
        }
        else if (!caught.ivs.isEmpty) {
            parts.append(NSAttributedString(string: "\(caught.ivs.perfectCount)IV", attributes: [.foregroundColor: textColor]))
        }
        if (!caught.evs.isEmpty && !showsIVValues) {
            parts.append(NSAttributedString(string: "\(caught.evs.total) EVs", attributes: [.foregroundColor: textColor]))
        }
        guard !parts.isEmpty else { return NSAttributedString(string: "Not logged", attributes: [.foregroundColor: textColor]) }
        let summary = NSMutableAttributedString()
        for (index, part) in parts.enumerated() {
            if (index > 0) {
                summary.append(NSAttributedString(string: " · ", attributes: [.foregroundColor: textColor]))
            }
            summary.append(part)
        }
        return summary
    }

    fileprivate func makeEvolveCell() -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        let selectedBackground = UIView()
        selectedBackground.backgroundColor = Color.surfaceRaised
        cell.selectedBackgroundView = selectedBackground
        cell.textLabel?.textColor = Color.textPrimary
        cell.textLabel?.font = UIFont.make(.body)
        cell.detailTextLabel?.textColor = Color.textTertiary
        cell.detailTextLabel?.font = UIFont.make(.footnote)
        cell.accessoryType = .disclosureIndicator
        cell.textLabel?.text = "Evolve"
        let names = details.evolutionTargets.map { $0.name }
        let origin = details.evolvedFromName.map { "Caught as \($0) · " } ?? ""
        cell.detailTextLabel?.text = origin + names.joined(separator: ", ")
        cell.imageView?.image = UIImage.makeSymbol("arrow.2.circlepath", pointSize: 18, weight: .medium)?.padded(to: CGSize(width: 30, height: 30))
        cell.imageView?.tintColor = Color.accent
        return cell
    }

    fileprivate func makeDetailCell(for row: Row) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: cellIdentifier) ?? UITableViewCell(style: .value1, reuseIdentifier: cellIdentifier)
        cell.textLabel?.text = row.title
        cell.textLabel?.textColor = Color.textPrimary
        cell.detailTextLabel?.text = row.value
        cell.detailTextLabel?.textColor = Color.textTertiary
        cell.backgroundColor = Color.surface
        let selectedBackground = UIView()
        selectedBackground.backgroundColor = Color.surfaceRaised
        cell.selectedBackgroundView = selectedBackground
        let iconSize = CGSize(width: CatchDetailTVC.rowIconSide, height: CatchDetailTVC.rowIconSide)
        cell.imageView?.image = row.image.map { row.isSymbol ? $0.padded(to: iconSize) : $0.resized(to: iconSize) }
        cell.imageView?.tintColor = Color.accent
        cell.imageView?.layer.magnificationFilter = .nearest
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        let section = Section(rawValue: indexPath.section)
        return section == .details || section == .about || section == .battle || section == .evolution || section == .delete
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if (Section(rawValue: indexPath.section) == .delete) {
            confirmDelete()
            return
        }
        if let section = Section(rawValue: indexPath.section), section == .about || section == .battle {
            switch (section == .about ? aboutRows : battleRows)[indexPath.row] {
            case .caughtAs:
                showCaughtAsPicker()
            case .form:
                showFormPicker()
            case .nickname:
                showNicknameEditor()
            case .gender:
                if !details.gender.isFixed {
                    showGenderPicker()
                }
            case .nature:
                showNaturePicker()
            case .ability:
                if details.ability?.isFixed == false {
                    showAbilityPicker()
                }
            case .moves:
                showMovesPicker()
            case .stats:
                navigationController?.pushViewController(CatchStatsVC(container: container, caught: caught), animated: true)
            case .readiness:
                if let battler = battler {
                    navigationController?.pushViewController(BattleReadinessVC(container: container, battler: battler, level: .fifty), animated: true)
                }
            case .training:
                navigationController?.pushViewController(TrainingPlannerVC(container: container, catchId: catchId, level: .fifty), animated: true)
            }
            return
        }
        if (Section(rawValue: indexPath.section) == .evolution) {
            showEvolvePicker()
            return
        }
        guard Section(rawValue: indexPath.section) == .details else { return }
        switch rows[indexPath.row].field {
        case .ball:
            showBallPicker()
        case .game:
            showGamePicker()
        case .method:
            showMethodPicker()
        case .encounters:
            showEncountersEditor()
        case .caughtDate:
            present(CatchDatePickerVC.makeNavigationController(initialDate: caught.caughtDate) { [weak self] date in
                self?.save(.caughtDate(date))
            }, animated: true)
        case .phases:
            let phases = PhasesTVC(container: container, source: .caught(catchId))
            phases.onChange = { [weak self] in self?.reloadRows() }
            navigationController?.pushViewController(phases, animated: true)
        case .livesIn:
            showMovePicker()
        }
    }

    // MARK: Traits

    fileprivate func showNicknameEditor() {
        let maximumLength = Catch.maximumNicknameLength
        presentTextInput(title: "Nickname",
                         message: "Up to \(maximumLength) characters. Leave it empty to remove the nickname.",
                         text: caught.nickname,
                         placeholder: caught.pokemonName,
                         isValid: { $0.count <= maximumLength }) { [weak self] nickname in
            self?.save(.nickname(nickname))
        }
    }

    fileprivate func showGenderPicker() {
        let genders = details.gender.choices
        let options = genders.map { PickerOption(title: $0.name, subtitle: $0.symbol, subtitleColor: $0.color) }
        let picker = OptionPickerTVC(title: "Gender", options: options, selectedIndex: details.gender.value.flatMap { genders.firstIndex(of: $0) }) { [weak self] index in
            self?.save(.gender(index.map { genders[$0] }))
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func showAbilityPicker() {
        guard let choices = details.ability?.choices else { return }
        let options = choices.map { PickerOption(title: $0.name, subtitle: $0.isHidden ? "Hidden ability" : nil) }
        let picker = OptionPickerTVC(title: "Ability", options: options, selectedIndex: choices.firstIndex { $0.id == caught.ability }) { [weak self] index in
            self?.save(.ability(index.map { choices[$0].id }))
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func showCaughtAsPicker() {
        let stages = details.earlierStages + [NamedPokemon(number: caught.number, name: caught.pokemonName)]
        let items = stages.map { IconGridItem(title: $0.name, image: PokemonSprites.makeImage(pokemonName: $0.name)) }
        let current = stages.firstIndex { $0.number == (caught.evolvedFrom ?? caught.number) }
        showPicker(title: "Caught As", caption: "\(caught.pokemonName) was caught as", items: items, columns: 3, currentIndex: current) { [weak self] index in
            self?.save(.caughtAs(stages[index].number))
        }
    }

    fileprivate func showFormPicker() {
        guard let choices = details.formChoices else { return }
        let picker = FormPicker.make(pokemonName: caught.pokemonName, choices: choices, selectedFormId: caught.formId) { [weak self] formId in
            self?.save(.form(formId))
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func showMovesPicker() {
        guard let learnableMoves = container.getLearnableMoves.handle(GetLearnableMovesQuery(catchId: catchId)) else { return }
        let picker = CatchMovesTVC(learnableMoves: learnableMoves) { [weak self] moveIds in
            self?.save(.moves(moveIds))
        }
        present(picker.wrapInSheet(), animated: true)
    }

    fileprivate func showNaturePicker() {
        let picker = NaturePickerVC(selected: caught.nature) { [weak self] nature in
            self?.save(.nature(nature))
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    // MARK: Save files

    fileprivate func makeGameValue() -> String {
        guard let origin = whereabouts?.origin else { return caught.game.displayName }
        return "\(caught.game.displayName) · \(origin.title)"
    }

    fileprivate func makeSaveFileRows() -> [Row] {
        guard let whereabouts = whereabouts, whereabouts.home != nil || !whereabouts.moveChoices.isEmpty else { return [] }
        return [Row(field: .livesIn, title: "Lives in", value: whereabouts.home.map { $0.game == caught.game ? $0.title : $0.titleWithGame } ?? "Not set",
                    image: UIImage.makeSymbol("house", pointSize: 18, weight: .medium), isSymbol: true)]
    }

    fileprivate func pickSaveFile(_ saveFile: SaveFileSummary) {
        if saveFile.game != caught.game {
            try? container.updateCatch.handle(UpdateCatchCommand(catchId: catchId, change: .game(saveFile.game)))
        }
        container.setCatchOrigin.handle(SetCatchOriginCommand(catchId: catchId, saveFileId: saveFile.id))
        reloadRows()
        AchievementAnnouncer.announceNewUnlocks(using: container)
    }

    fileprivate func showMovePicker() {
        guard let whereabouts = whereabouts else { return }
        let reachableIds = Set(whereabouts.moveChoices.map { $0.id } + [whereabouts.home?.id].compactMap { $0 })
        let saveFiles = whereabouts.saveFiles.filter { reachableIds.contains($0.id) }
        let homeIndex = whereabouts.home.flatMap { home in saveFiles.firstIndex { $0.id == home.id } }
        let picker = GridPickerVC(title: "Lives In", caption: "Move to", items: saveFiles.map { GameSelector.makeItem(for: $0) }, columns: 3,
                                  currentIndex: homeIndex, legend: makeHistoryLegend(for: whereabouts)) { [weak self] index in
            guard let self = self, index != homeIndex else { return }
            self.container.moveCatch.handle(MoveCatchCommand(catchId: self.catchId, saveFileId: saveFiles[index].id))
            self.reloadRows()
        }
        if whereabouts.canUndoMove {
            picker.gridView.actions = [IconGridAction(title: "Undo Last Move", symbol: "arrow.uturn.left", isDestructive: true)]
            picker.gridView.onAction = { [weak self, weak picker] _ in
                guard let self = self else { return }
                self.container.moveCatch.handle(UndoCatchMoveCommand(catchId: self.catchId))
                Haptics.tap()
                self.reloadRows()
                picker?.navigationController?.popViewController(animated: true)
            }
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func makeHistoryLegend(for whereabouts: CatchWhereabouts) -> UIView {
        let card = UIView()
        card.backgroundColor = Color.surface
        card.layer.cornerRadius = CornerRadius.standard
        let label = UILabel(style: .footnote, color: Color.textSecondary, lines: 0)
        label.text = makeHistoryText(for: whereabouts)
        card.addAutoLayoutSubviews(label)
        label.pinEdges(to: card, insets: UIEdgeInsets(top: Spacing.medium, left: Spacing.large, bottom: Spacing.medium, right: Spacing.large))
        return card
    }

    fileprivate func makeHistoryText(for whereabouts: CatchWhereabouts) -> String? {
        guard !whereabouts.history.isEmpty else { return "Pick the save file it lives in now. Each move is kept as history." }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return whereabouts.history.map { stop in
            "\(stop.isCaught ? "Caught on" : "Moved to") \(stop.saveFile.titleWithGame) · \(formatter.string(from: stop.date))"
        }.joined(separator: "\n")
    }

    // MARK: Evolve

    fileprivate func showEvolvePicker() {
        let targets = details.evolutionTargets
        let items = targets.map { IconGridItem(title: $0.name, image: PokemonSprites.makeImage(pokemonName: $0.name)) }
        showPicker(title: "Evolve", caption: "Evolve \(caught.pokemonName) into", items: items, columns: 3, currentIndex: nil) { [weak self] index in
            self?.confirmEvolve(into: targets[index])
        }
    }

    fileprivate func confirmEvolve(into target: NamedPokemon) {
        let alert = UIAlertController(title: "Evolve into \(target.name)?",
                                      message: "This \(caught.pokemonName)'s details, EVs and IVs move to \(target.name). You can change it back later.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Evolve", style: .default) { [weak self] _ in
            self?.evolve(into: target)
        })
        alert.view.tintColor = Color.accent
        present(alert, animated: true)
    }

    fileprivate func evolve(into target: NamedPokemon) {
        guard (try? container.evolveCatch.handle(EvolveCatchCommand(catchId: catchId, targetNumber: target.number))) != nil else { return }
        let evolution = EvolutionVC(oldName: caught.pokemonName, oldFormId: caught.formId, newName: target.name) { [weak self] in
            guard let self = self else { return }
            AchievementAnnouncer.announceNewUnlocks(using: self.container)
        }
        reloadRows()
        present(evolution, animated: true)
    }


    fileprivate func showBallPicker() {
        showPicker(title: "Ball", caption: "Caught in", items: ballGrid.items, columns: 4, currentIndex: ballGrid.findIndex(of: caught.caughtBall)) { [weak self] index in
            guard let self = self else { return }
            self.save(.ball(self.ballGrid.ballNames[index]))
        }
    }

    fileprivate func showGamePicker() {
        let choices = container.getGameChoices.handle(GetGameChoicesQuery(number: caught.number, keeping: caught.game))
        let saveFiles = caught.isFailed ? [] : whereabouts?.saveFiles ?? []
        let picker = GameSelector.makeWithSaveFiles(choices: choices, saveFiles: saveFiles, selectedGame: caught.game, selectedSaveFile: whereabouts?.origin?.id,
                                                    pokemonName: caught.pokemonName, caption: "Caught in", onSelectGame: { [weak self] game in
            guard let self = self, game != self.caught.game else { return }
            self.save(.game(game))
        }, onSelectSaveFile: { [weak self] saveFile in
            self?.pickSaveFile(saveFile)
        })
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func showMethodPicker() {
        var methods = GamesList.games[caught.game]?.availableMethods ?? [.Encounters]
        if !methods.contains(caught.huntMethod) {
            methods.append(caught.huntMethod)
        }
        let items = methods.map { IconGridItem(title: $0.rawValue, image: PixelArt.makeCenteredImage(named: $0.rawValue)) }
        showPicker(title: "Method", caption: "Methods in \(caught.game.displayName)", items: items, columns: 3, currentIndex: methods.firstIndex(of: caught.huntMethod)) { [weak self] index in
            self?.save(.huntMethod(methods[index]))
        }
    }

    fileprivate func showPicker(title: String, caption: String, items: [IconGridItem], columns: Int, currentIndex: Int?, onPick: @escaping (Int) -> Void) {
        let picker = GridPickerVC(title: title, caption: caption, items: items, columns: columns, currentIndex: currentIndex, onPick: onPick)
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func showEncountersEditor() {
        let alert = UIAlertController(title: "Encounters", message: "How many encounters did it take?", preferredStyle: .alert)
        alert.addTextField { [caught] textField in
            textField.text = "\(caught.encounters)"
            textField.keyboardType = .numberPad
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
            guard let text = alert?.textFields?.first?.text,
                  let encounters = CatchRules.parseEncounters(from: text) else {
                return
            }
            self?.save(.encounters(encounters))
        })
        present(alert, animated: true)
    }
}

extension UIImage {
    func resized(to size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            context.cgContext.interpolationQuality = .none
            let scale = min(size.width / self.size.width, size.height / self.size.height)
            let drawSize = CGSize(width: self.size.width * scale, height: self.size.height * scale)
            draw(in: CGRect(x: (size.width - drawSize.width) / 2, y: (size.height - drawSize.height) / 2, width: drawSize.width, height: drawSize.height))
        }
    }
}

extension UIImage {
    func padded(to size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        let padded = renderer.image { _ in
            draw(at: CGPoint(x: (size.width - self.size.width) / 2, y: (size.height - self.size.height) / 2))
        }
        return padded.withRenderingMode(.alwaysTemplate)
    }
}
