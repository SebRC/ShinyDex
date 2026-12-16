import UIKit

final class SaveFileFormTVC: UITableViewController, UITextFieldDelegate {
    fileprivate enum Section {
        case details
        case ground
        case timeOfDay
        case weather
    }

    fileprivate enum Row {
        case game
        case label
        case trainerName
        case trainerGender
        case trainerId
        case language
    }

    fileprivate let container: AppContainer
    fileprivate let editedSaveFile: SaveFileSummary?
    fileprivate let onSave: (SaveFileID) -> Void
    fileprivate var game: Games?
    fileprivate var fields: SaveFileFields
    fileprivate let rows: [Row]
    fileprivate let sections: [Section]
    fileprivate let initialGround: LivesHereGround?
    fileprivate var ground: LivesHereGround?
    fileprivate let initialWeather: LivesHereWeather?
    fileprivate var weather: LivesHereWeather?
    fileprivate var weatherPicker: PreviewChoicePicker?
    fileprivate var timePicker: PreviewChoicePicker?
    fileprivate let initialTimeOfDay: LivesHereTimeOfDay?
    fileprivate var timeOfDay: LivesHereTimeOfDay?
    fileprivate lazy var saveButton = UIBarButtonItem(title: "Save", style: .done, target: self, action: #selector(savePressed))

    init(container: AppContainer, editing: SaveFileSummary? = nil, livesHereGround: LivesHereGround? = nil, livesHereWeather: LivesHereWeather? = nil,
         livesHereTimeOfDay: LivesHereTimeOfDay? = nil, onSave: @escaping (SaveFileID) -> Void) {
        self.container = container
        self.editedSaveFile = editing
        self.onSave = onSave
        game = editing?.game
        fields = SaveFileFields(label: editing.map { $0.label == $0.game.rawValue ? nil : $0.label } ?? nil, trainerName: editing?.trainerName,
                                trainerId: editing?.trainerId, language: editing?.language, trainerGender: editing?.trainerGender)
        rows = (editing == nil ? [.game] : []) + [.label, .trainerName, .trainerGender, .trainerId, .language]
        initialGround = livesHereGround
        ground = livesHereGround
        initialWeather = livesHereWeather
        weather = livesHereWeather
        initialTimeOfDay = livesHereTimeOfDay
        timeOfDay = livesHereTimeOfDay
        sections = [.details] + (livesHereGround == nil ? [] : [.ground]) + (livesHereTimeOfDay == nil ? [] : [.timeOfDay]) + (livesHereWeather == nil ? [] : [.weather])
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = editedSaveFile == nil ? "New Save File" : "Edit Save File"
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Cancel", style: .plain, target: self, action: #selector(cancelPressed))
        navigationItem.rightBarButtonItem = saveButton
        tableView.backgroundColor = Color.background
        tableView.register(FormTextFieldCell.self, forCellReuseIdentifier: FormTextFieldCell.reuseIdentifier)
        updateSaveButton()
    }

    fileprivate func updateSaveButton() {
        saveButton.isEnabled = game != nil
    }

    // MARK: Table view

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch sections[section] {
        case .details: return rows.count
        case .ground, .timeOfDay, .weather: return 1
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch sections[section] {
        case .details: return nil
        case .ground: return SectionHeaderView.make(for: tableView, title: "Lives here ground")
        case .timeOfDay: return SectionHeaderView.make(for: tableView, title: "Lives here time of day")
        case .weather: return SectionHeaderView.make(for: tableView, title: "Lives here weather")
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch sections[section] {
        case .details: return "Everything but the game is optional. The trainer details match your trainer card, so you can tell copies of the same game apart."
        case .ground: return "What the shinies living in this save file walk around on."
        case .timeOfDay: return "Auto follows your phone's clock."
        case .weather: return "Auto picks weather that suits the ground and time of day."
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch sections[indexPath.section] {
        case .ground: return makePickerCell(makeGroundPicker())
        case .timeOfDay: return makePickerCell(makeTimePicker())
        case .weather: return makePickerCell(makeWeatherPicker())
        case .details: break
        }
        switch rows[indexPath.row] {
        case .game:
            return makeValueCell(title: "Game", value: game?.displayName ?? "Choose", image: game?.icon)
        case .language:
            return makeValueCell(title: "Language", value: fields.language?.title ?? "Not set", image: nil)
        case .trainerGender:
            return makeValueCell(title: "Boy or Girl", value: fields.trainerGender?.title ?? "Not set", image: nil)
        case .label:
            return makeFieldCell(title: "Name", text: fields.label, placeholder: game?.displayName ?? "Optional", keyboard: .default, tag: 0)
        case .trainerName:
            return makeFieldCell(title: "Trainer", text: fields.trainerName, placeholder: "Optional", keyboard: .default, tag: 1)
        case .trainerId:
            return makeFieldCell(title: "Trainer ID", text: fields.trainerId.map(SaveFileSummary.formatTrainerId), placeholder: "00000", keyboard: .numberPad, tag: 2)
        }
    }

    fileprivate func makeValueCell(title: String, value: String, image: UIImage?) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.textLabel?.text = title
        cell.textLabel?.font = UIFont.make(.body)
        cell.textLabel?.textColor = Color.textPrimary
        cell.detailTextLabel?.text = value
        cell.detailTextLabel?.font = UIFont.make(.body)
        cell.detailTextLabel?.textColor = Color.textSecondary
        cell.imageView?.image = image
        cell.imageView?.layer.magnificationFilter = .nearest
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    fileprivate func makeGroundPicker() -> PreviewChoicePicker {
        let grounds = LivesHereGround.allCases
        let choices = grounds.map { PreviewChoice(title: $0.title, preview: LivesHereGroundArt.make(for: $0).makePreview(side: PreviewChoicePicker.previewSide, pixelScale: 2)) }
        let picker = PreviewChoicePicker(choices: choices, selectedIndex: grounds.firstIndex(of: ground ?? .plains) ?? 0)
        picker.onSelect = { [weak self] index in
            self?.ground = grounds[index]
            self?.refreshDependentPreviews()
        }
        return picker
    }

    fileprivate func makeWeatherPicker() -> PreviewChoicePicker {
        let weathers = LivesHereWeather.allCases
        let choices = zip(weathers, makeWeatherPreviews()).map { PreviewChoice(title: $0.title, preview: $1) }
        let picker = PreviewChoicePicker(choices: choices, selectedIndex: weathers.firstIndex(of: weather ?? .auto) ?? 0)
        picker.onSelect = { [weak self] index in
            self?.weather = weathers[index]
        }
        weatherPicker = picker
        return picker
    }

    fileprivate func makeWeatherPreviews() -> [UIImage?] {
        let time = (timeOfDay ?? .auto).resolveNow()
        return LivesHereWeather.allCases.map { $0.makePreview(over: ground ?? .plains, at: time, side: PreviewChoicePicker.previewSide, pixelScale: 2) }
    }

    fileprivate func makeTimePicker() -> PreviewChoicePicker {
        let times = LivesHereTimeOfDay.allCases
        let choices = zip(times, makeTimePreviews()).map { PreviewChoice(title: $0.title, preview: $1) }
        let picker = PreviewChoicePicker(choices: choices, selectedIndex: times.firstIndex(of: timeOfDay ?? .auto) ?? 0)
        picker.onSelect = { [weak self] index in
            self?.timeOfDay = times[index]
            self?.weatherPicker?.updatePreviews(self?.makeWeatherPreviews() ?? [])
        }
        timePicker = picker
        return picker
    }

    fileprivate func makeTimePreviews() -> [UIImage?] {
        return LivesHereTimeOfDay.allCases.map { $0.makePreview(over: ground ?? .plains, side: PreviewChoicePicker.previewSide, pixelScale: 2) }
    }

    fileprivate func refreshDependentPreviews() {
        timePicker?.updatePreviews(makeTimePreviews())
        weatherPicker?.updatePreviews(makeWeatherPreviews())
    }

    fileprivate func makePickerCell(_ picker: PreviewChoicePicker) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.selectionStyle = .none
        cell.contentView.addAutoLayoutSubviews(picker)
        NSLayoutConstraint.activate([
            picker.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: Spacing.medium),
            picker.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
            picker.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
            picker.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -Spacing.medium)
        ])
        return cell
    }

    fileprivate func makeFieldCell(title: String, text: String?, placeholder: String, keyboard: UIKeyboardType, tag: Int) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: FormTextFieldCell.reuseIdentifier) as! FormTextFieldCell
        cell.configure(title: title, text: text, placeholder: placeholder, keyboard: keyboard)
        cell.textField.tag = tag
        cell.textField.delegate = self
        cell.textField.removeTarget(nil, action: nil, for: .editingChanged)
        cell.textField.addTarget(self, action: #selector(fieldChanged(_:)), for: .editingChanged)
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard sections[indexPath.section] == .details else { return }
        switch rows[indexPath.row] {
        case .game:
            view.endEditing(true)
            let picker = GameSelector.make(selectedGame: game, caption: "Save file for") { [weak self] game in
                self?.selectGame(game)
            }
            navigationController?.pushViewController(picker, animated: true)
        case .language:
            view.endEditing(true)
            showLanguagePicker(from: tableView.cellForRow(at: indexPath))
        case .trainerGender:
            view.endEditing(true)
            showTrainerGenderPicker(from: tableView.cellForRow(at: indexPath))
        default:
            (tableView.cellForRow(at: indexPath) as? FormTextFieldCell)?.textField.becomeFirstResponder()
        }
    }

    fileprivate func selectGame(_ game: Games) {
        self.game = game
        if let gender = fields.trainerGender, !game.trainerGenders.contains(gender) {
            fields.trainerGender = nil
        }
        updateSaveButton()
        tableView.reloadData()
    }

    fileprivate func showLanguagePicker(from cell: UITableViewCell?) {
        let sheet = UIAlertController(title: "Language", message: nil, preferredStyle: .actionSheet)
        for language in GameLanguage.allCases {
            sheet.addAction(UIAlertAction(title: language.title, style: .default) { [weak self] _ in self?.setLanguage(language) })
        }
        sheet.addAction(UIAlertAction(title: "Not set", style: .default) { [weak self] _ in self?.setLanguage(nil) })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.view.tintColor = Color.accent
        sheet.popoverPresentationController?.sourceView = cell
        sheet.popoverPresentationController?.sourceRect = cell?.bounds ?? .zero
        present(sheet, animated: true)
    }

    fileprivate func setLanguage(_ language: GameLanguage?) {
        fields.language = language
        tableView.reloadData()
    }

    fileprivate func showTrainerGenderPicker(from cell: UITableViewCell?) {
        let sheet = UIAlertController(title: "Are you a boy or a girl?", message: nil, preferredStyle: .actionSheet)
        for gender in game?.trainerGenders ?? TrainerGender.allCases {
            sheet.addAction(UIAlertAction(title: gender.title, style: .default) { [weak self] _ in self?.setTrainerGender(gender) })
        }
        sheet.addAction(UIAlertAction(title: "Not set", style: .default) { [weak self] _ in self?.setTrainerGender(nil) })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.view.tintColor = Color.accent
        sheet.popoverPresentationController?.sourceView = cell
        sheet.popoverPresentationController?.sourceRect = cell?.bounds ?? .zero
        present(sheet, animated: true)
    }

    fileprivate func setTrainerGender(_ gender: TrainerGender?) {
        fields.trainerGender = gender
        tableView.reloadData()
    }

    // MARK: Fields

    @objc fileprivate func fieldChanged(_ textField: UITextField) {
        switch textField.tag {
        case 0: fields.label = textField.text
        case 1: fields.trainerName = textField.text
        default: fields.trainerId = textField.text.flatMap { Int($0) }
        }
    }

    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        let updated = ((textField.text ?? "") as NSString).replacingCharacters(in: range, with: string)
        switch textField.tag {
        case 0: return updated.count <= SaveFile.maximumLabelLength
        case 1: return updated.count <= SaveFile.maximumTrainerNameLength
        default: return updated.isEmpty || (updated.allSatisfy(\.isNumber) && (Int(updated).map(SaveFile.trainerIdRange.contains) ?? false))
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    // MARK: Actions

    @objc fileprivate func cancelPressed() {
        dismiss(animated: true)
    }

    @objc fileprivate func savePressed() {
        view.endEditing(true)
        if let editing = editedSaveFile {
            container.updateSaveFile.handle(UpdateSaveFileCommand(saveFileId: editing.id, fields: fields))
            if let ground = ground, ground != initialGround {
                container.setLivesHereGround.handle(SetLivesHereGroundCommand(saveFileId: editing.id, ground: ground))
            }
            if let timeOfDay = timeOfDay, timeOfDay != initialTimeOfDay {
                container.setLivesHereTimeOfDay.handle(SetLivesHereTimeOfDayCommand(saveFileId: editing.id, timeOfDay: timeOfDay))
            }
            if let weather = weather, weather != initialWeather {
                container.setLivesHereWeather.handle(SetLivesHereWeatherCommand(saveFileId: editing.id, weather: weather))
            }
            dismiss(animated: true) { [onSave] in onSave(editing.id) }
            return
        }
        guard let game = game else { return }
        let id = container.createSaveFile.handle(CreateSaveFileCommand(game: game, fields: fields))
        Haptics.playSuccess()
        dismiss(animated: true) { [onSave] in onSave(id) }
    }
}

final class FormTextFieldCell: UITableViewCell {
    static let reuseIdentifier = "formTextFieldCell"

    let textField = UITextField()
    fileprivate let titleLabel = UILabel(style: .body, color: Color.textPrimary)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Color.surface
        selectionStyle = .none
        textField.font = UIFont.make(.body)
        textField.textColor = Color.textSecondary
        textField.textAlignment = .right
        textField.clearButtonMode = .whileEditing
        textField.autocorrectionType = .no
        textField.returnKeyType = .done
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        contentView.addAutoLayoutSubviews(titleLabel, textField)
        let margins = contentView.layoutMarginsGuide
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: margins.centerYAnchor),
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: margins.topAnchor),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: margins.bottomAnchor),
            textField.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: Spacing.medium),
            textField.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            textField.centerYAnchor.constraint(equalTo: margins.centerYAnchor),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, text: String?, placeholder: String, keyboard: UIKeyboardType) {
        titleLabel.text = title
        textField.text = text
        textField.placeholder = placeholder
        textField.keyboardType = keyboard
        textField.autocapitalizationType = keyboard == .numberPad ? .none : .words
        textField.accessibilityLabel = title
    }
}
