import UIKit

final class ChallengesTVC: UITableViewController {
    fileprivate enum Challenge: CaseIterable {
        case bingo
        case unown

        var title: String {
            switch self {
            case .bingo: return "Shiny Bingo"
            case .unown: return "Unown Challenge"
            }
        }
    }

    fileprivate let container: AppContainer
    fileprivate var progress: ChallengesProgress?

    init(container: AppContainer) {
        self.container = container
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Challenges"
        navigationItem.largeTitleDisplayMode = .always
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 80
        tableView.register(MenuCell.self, forCellReuseIdentifier: MenuCell.reuseIdentifier)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        progress = container.readChallengesProgress(from: container.getMenuSummary.handle(GetMenuSummaryQuery()))
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return Challenge.allCases.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: MenuCell.reuseIdentifier, for: indexPath) as! MenuCell
        let challenge = Challenge.allCases[indexPath.row]
        let image = UIImage.makeSymbol(findSymbolName(for: challenge), pointSize: 20, weight: .medium)?.padded(to: MenuCell.iconSize)
        cell.configure(title: challenge.title, subtitle: getProgressText(for: challenge), image: image)
        return cell
    }

    fileprivate func findSymbolName(for challenge: Challenge) -> String {
        switch challenge {
        case .bingo: return "square.grid.3x3.fill"
        case .unown: return progress?.unownChallenges.symbolName ?? UnownLetter.question.symbolName
        }
    }

    fileprivate func getProgressText(for challenge: Challenge) -> String {
        switch challenge {
        case .bingo: return progress?.bingoText ?? ""
        case .unown: return progress?.unownText ?? ""
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let viewController: UIViewController
        switch Challenge.allCases[indexPath.row] {
        case .bingo: viewController = BingoBoardsTVC(container: container)
        case .unown: viewController = UnownChallengesTVC(container: container)
        }
        navigationController?.pushViewController(viewController, animated: true)
    }
}
