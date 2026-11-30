import UIKit

final class SafariObjectGuideVC: UITableViewController {
    fileprivate enum Section {
        case objects(SafariObjectGuide.Group)
        case growth
        case rules
    }

    fileprivate static let noteIdentifier = "safariGuideNoteCell"

    fileprivate let guide: SafariObjectGuide
    fileprivate let sections: [Section]

    static func makeBarButton(container: AppContainer, presentingFrom presenter: UIViewController) -> UIBarButtonItem {
        let button = UIBarButtonItem(image: UIImage(systemName: "info.circle"), primaryAction: UIAction { [weak presenter] _ in
            let guide = container.getSafariObjectGuide.handle(GetSafariObjectGuideQuery())
            let navigation = ShinyNavigationController(rootViewController: SafariObjectGuideVC(guide: guide))
            navigation.sheetPresentationController?.prefersGrabberVisible = true
            presenter?.present(navigation, animated: true)
        })
        button.accessibilityLabel = "Object guide"
        return button
    }

    init(guide: SafariObjectGuide) {
        self.guide = guide
        sections = guide.groups.map { .objects($0) } + [.growth, .rules]
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Object Guide"
        navigationItem.largeTitleDisplayMode = .never
        let closeButton = UIBarButtonItem(image: UIImage(systemName: "xmark"), style: .plain, target: self, action: #selector(closePressed))
        closeButton.accessibilityLabel = "Close"
        navigationItem.rightBarButtonItem = closeButton
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 72
        tableView.register(SafariObjectGuideCell.self, forCellReuseIdentifier: SafariObjectGuideCell.reuseIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: SafariObjectGuideVC.noteIdentifier)
    }

    @objc fileprivate func closePressed() {
        dismiss(animated: true)
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch sections[section] {
        case .objects(let group): return group.objects.count
        case .growth: return guide.groups.count
        case .rules: return 1
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch sections[section] {
        case .objects(let group): return SectionHeaderView.make(for: tableView, title: "\(group.type.title) objects")
        case .growth: return SectionHeaderView.make(for: tableView, title: "Worth over time")
        case .rules: return SectionHeaderView.make(for: tableView, title: "Good to know")
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch sections[indexPath.section] {
        case .objects(let group):
            let cell = tableView.dequeueReusableCell(withIdentifier: SafariObjectGuideCell.reuseIdentifier, for: indexPath) as! SafariObjectGuideCell
            let object = group.objects[indexPath.row]
            cell.configure(image: object.image, title: object.title, detail: "\(object.sizeText) · Counts as \(group.type.title)")
            return cell
        case .growth:
            let group = guide.groups[indexPath.row]
            let steps = group.worthChanges.map { "×\($0.pointsPerObject) at day \($0.days)" }.joined(separator: " · ")
            return makeNoteCell(at: indexPath, title: group.type.title, text: "×1 at first · \(steps)")
        case .rules:
            return makeNoteCell(at: indexPath, title: nil, text: [
                "Each area holds up to \(guide.maximumObjects) objects, whatever their size.",
                "Every object adds its worth to its type's points, and a bonus Pokémon shows up once its type has enough points.",
                "Days only build up while the area is in the zone, and they're kept if you take it out.",
                "Benches, fences, signs, lamps, statues and other decorations don't count towards any type."
            ].joined(separator: "\n\n"))
        }
    }

    fileprivate func makeNoteCell(at indexPath: IndexPath, title: String?, text: String) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SafariObjectGuideVC.noteIdentifier, for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = title
        content.textProperties.font = UIFont.make(.body, weight: .semibold)
        content.textProperties.color = Color.textPrimary
        content.secondaryText = text
        content.secondaryTextProperties.font = UIFont.make(.footnote)
        content.secondaryTextProperties.color = Color.textSecondary
        content.textToSecondaryTextVerticalPadding = Spacing.extraSmall
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.selectionStyle = .none
        return cell
    }
}

final class SafariObjectGuideCell: UITableViewCell {
    static let reuseIdentifier = "safariObjectGuideCell"
    fileprivate static let imageSide: CGFloat = 56

    fileprivate let objectImageView = UIImageView()
    fileprivate let titleLabel = UILabel(style: .body, weight: .semibold)
    fileprivate let detailLabel = UILabel(style: .footnote, color: Color.textTertiary, lines: 0)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Color.surface
        selectionStyle = .none
        objectImageView.contentMode = .scaleAspectFit
        let labels = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        labels.axis = .vertical
        labels.spacing = 2
        let row = UIStackView(arrangedSubviews: [objectImageView, labels])
        row.alignment = .center
        row.spacing = Spacing.medium
        contentView.addAutoLayoutSubviews(row)
        row.pinEdges(to: contentView, insets: UIEdgeInsets(top: Spacing.small, left: Spacing.large, bottom: Spacing.small, right: Spacing.large))
        NSLayoutConstraint.activate([
            objectImageView.widthAnchor.constraint(equalToConstant: SafariObjectGuideCell.imageSide),
            objectImageView.heightAnchor.constraint(equalToConstant: SafariObjectGuideCell.imageSide)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(image: UIImage?, title: String, detail: String) {
        objectImageView.image = image
        titleLabel.text = title
        detailLabel.text = detail
        accessibilityLabel = "\(title), \(detail)"
    }
}
