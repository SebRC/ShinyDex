import UIKit

final class UnownChallengesTVC: UITableViewController {
    fileprivate enum Section {
        case start
        case challenges(title: String, [UnownChallengeDetails])
    }

    fileprivate static let cellIdentifier = "unownChallengeCell"

    fileprivate let container: AppContainer
    fileprivate var sections = [Section]()

    init(container: AppContainer) {
        self.container = container
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Unown Challenge"
        navigationItem.largeTitleDisplayMode = .never
        let startButton = UIBarButtonItem(image: UIImage(systemName: "plus.circle"), style: .plain, target: self, action: #selector(startPressed))
        startButton.accessibilityLabel = "Start a challenge"
        navigationItem.rightBarButtonItem = startButton
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: UnownChallengesTVC.cellIdentifier)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadChallenges()
    }

    fileprivate func reloadChallenges() {
        let overview = container.getUnownChallenges.handle(GetUnownChallengesQuery())
        let groups = [("In progress", overview.inProgress), ("Completed", overview.completed)]
        sections = overview.isEmpty ? [.start] : groups.filter { !$0.1.isEmpty }.map { Section.challenges(title: $0.0, $0.1) }
        tableView.reloadData()
    }

    @objc fileprivate func startPressed() {
        let challengeId = container.startUnownChallenge.handle(StartUnownChallengeCommand())
        Haptics.playSuccess()
        showChallenge(challengeId)
    }

    fileprivate func showChallenge(_ challengeId: UnownChallengeID) {
        guard let challenge = UnownChallengeVC(container: container, challengeId: challengeId) else { return }
        navigationController?.pushViewController(challenge, animated: true)
    }

    // MARK: Table view

    override func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch sections[section] {
        case .start: return 1
        case .challenges(_, let challenges): return challenges.count
        }
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        switch sections[section] {
        case .start: return SectionHeaderView.make(for: tableView, title: "How it works")
        case .challenges(let title, _): return SectionHeaderView.make(for: tableView, title: title)
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard case .start = sections[section] else { return nil }
        return "Hunt a shiny Unown, then hunt a Pokémon whose name begins with the letter you got. With ! or ? you can hunt any Pokémon. Do it as many times as you like."
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: UnownChallengesTVC.cellIdentifier, for: indexPath)
        var content = UIListContentConfiguration.subtitleCell()
        content.textProperties.font = UIFont.make(.body, weight: .semibold)
        content.textProperties.color = Color.textPrimary
        content.secondaryTextProperties.font = UIFont.make(.footnote)
        content.secondaryTextProperties.color = Color.textTertiary
        content.imageProperties.maximumSize = CGSize(width: 56, height: 56)
        content.imageProperties.reservedLayoutSize = CGSize(width: 56, height: 56)
        switch sections[indexPath.section] {
        case .start:
            content.text = "Start a challenge"
            content.textProperties.color = Color.accent
            content.secondaryText = "Begins with a shiny Unown"
            content.image = UnownLetter.question.image
            cell.accessoryView = nil
            cell.accessoryType = .none
        case .challenges(_, let challenges):
            let challenge = challenges[indexPath.row]
            content.text = challenge.progressText
            content.secondaryText = challenge.detailText
            content.image = challenge.image
            cell.accessoryView = challenge.isComplete ? makeCompletedBadge() : nil
            cell.accessoryType = .disclosureIndicator
        }
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        return cell
    }

    fileprivate func makeCompletedBadge() -> UIView {
        let badge = UIImageView(image: UIImage.makeSymbol("checkmark.circle.fill", pointSize: 20, weight: .semibold))
        badge.tintColor = Color.success
        badge.isAccessibilityElement = true
        badge.accessibilityLabel = "Complete"
        return badge
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch sections[indexPath.section] {
        case .start: startPressed()
        case .challenges(_, let challenges): showChallenge(challenges[indexPath.row].id)
        }
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard case .challenges(_, let challenges) = sections[indexPath.section] else { return nil }
        let challengeId = challenges[indexPath.row].id
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            self?.presentDeleteUnownChallengeConfirmation {
                self?.container.deleteUnownChallenge.handle(DeleteUnownChallengeCommand(challengeId: challengeId))
                self?.reloadChallenges()
            }
            completion(true)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }
}

extension UIViewController {
    func presentDeleteUnownChallengeConfirmation(onConfirm: @escaping () -> Void) {
        presentDestructiveConfirmation(title: "Delete this challenge?", message: "Your catches stay in your collection.", destructiveTitle: "Delete", onConfirm: onConfirm)
    }
}
