import UIKit

final class EvolutionTreeVC: UIViewController {
    fileprivate let container: AppContainer
    fileprivate let number: Int
    fileprivate var includesOutsideScope = false
    fileprivate var hasPlayedEntrance = false
    fileprivate let familyLabel = UILabel(style: .title2, weight: .bold, lines: 0)
    fileprivate let progressView = DexProgressView()
    fileprivate lazy var familyRow = UIStackView(arrangedSubviews: [familyLabel])
    fileprivate lazy var header = UIStackView(arrangedSubviews: [familyRow, progressView])
    fileprivate let treeScrollView = UIScrollView()
    fileprivate var treeView: EvolutionTreeView?
    fileprivate let scopeLabel = UILabel(style: .footnote, color: Color.textTertiary, lines: 0)
    fileprivate let scopeButton = UIButton.make(.pill, title: "Show", symbolName: "eye", typeStyle: .footnote, symbolSize: 13)
    fileprivate lazy var scopeRow = UIStackView(arrangedSubviews: [scopeLabel, scopeButton])

    init(container: AppContainer, number: Int) {
        self.container = container
        self.number = number
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Evolution Tree"
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = Color.background
        layOutViews()
        scopeButton.addTarget(self, action: #selector(scopeButtonPressed), for: .touchUpInside)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadTree()
        if !hasPlayedEntrance {
            treeView?.prepareEntrance()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasPlayedEntrance else { return }
        hasPlayedEntrance = true
        treeView?.playEntrance()
    }

    fileprivate func layOutViews() {
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        treeScrollView.showsHorizontalScrollIndicator = false
        treeScrollView.clipsToBounds = false
        treeScrollView.contentInset = UIEdgeInsets(top: 0, left: Spacing.screenMargin, bottom: 0, right: Spacing.screenMargin)
        scopeRow.axis = .vertical
        scopeRow.alignment = .leading
        scopeRow.spacing = Spacing.small
        header.axis = .vertical
        familyRow.isLayoutMarginsRelativeArrangement = true
        familyRow.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: Spacing.screenMargin, bottom: 0, trailing: Spacing.screenMargin)
        familyLabel.accessibilityTraits = .header
        progressView.heightAnchor.constraint(equalToConstant: 52).isActive = true
        let stack = UIStackView(arrangedSubviews: [header, treeScrollView, scopeRow])
        stack.axis = .vertical
        stack.spacing = Spacing.extraLarge
        view.addAutoLayoutSubviews(scrollView)
        scrollView.pinEdges(to: view)
        scrollView.addAutoLayoutSubviews(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.large),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.extraLarge),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            scopeRow.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: Spacing.screenMargin),
            scopeRow.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -Spacing.screenMargin)
        ])
    }

    fileprivate func reloadTree() {
        let tree = container.getEvolutionTree.handle(GetEvolutionTreeQuery(number: number, includesOutsideScope: includesOutsideScope))
        show(tree)
        updateHeader(for: tree)
        updateScopeRow(outsideScopeCount: tree.outsideScopeCount)
    }

    fileprivate func show(_ tree: EvolutionTree) {
        treeView?.removeFromSuperview()
        let treeView = EvolutionTreeView(tree: tree) { [weak self] number in
            self?.openTracker(for: number)
        }
        treeScrollView.addAutoLayoutSubviews(treeView)
        let content = treeScrollView.contentLayoutGuide
        let frame = treeScrollView.frameLayoutGuide
        let fillsWidth = content.widthAnchor.constraint(equalTo: frame.widthAnchor, constant: -2 * Spacing.screenMargin)
        fillsWidth.priority = .defaultLow
        NSLayoutConstraint.activate([
            treeView.topAnchor.constraint(equalTo: content.topAnchor),
            treeView.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            treeView.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            treeView.leadingAnchor.constraint(greaterThanOrEqualTo: content.leadingAnchor),
            content.widthAnchor.constraint(greaterThanOrEqualTo: treeView.widthAnchor),
            content.widthAnchor.constraint(greaterThanOrEqualTo: frame.widthAnchor, constant: -2 * Spacing.screenMargin),
            fillsWidth,
            frame.heightAnchor.constraint(equalTo: content.heightAnchor)
        ])
        NSLayoutConstraint.activate(treeView.findScrollingRows().map { $0.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -2 * Spacing.screenMargin) })
        self.treeView = treeView
        view.layoutIfNeeded()
        treeView.revealCurrentStage()
    }

    fileprivate func updateHeader(for tree: EvolutionTree) {
        let firstName = tree.firstStages.first?.name ?? ""
        familyLabel.text = tree.stageCount > 1 ? "\(firstName) family" : "\(firstName) doesn't evolve"
        progressView.set(caught: tree.caughtCount, total: tree.stageCount)
    }

    fileprivate func updateScopeRow(outsideScopeCount: Int) {
        scopeRow.isHidden = outsideScopeCount == 0
        guard outsideScopeCount > 0 else { return }
        if includesOutsideScope {
            scopeLabel.text = "Dimmed evolutions can't be found in the games in your hunting scope."
            scopeButton.setStyledTitle("Hide", typeStyle: .footnote)
            scopeButton.configuration?.image = UIImage.makeSymbol("eye.slash", pointSize: 13, weight: .bold)
            scopeButton.accessibilityLabel = "Hide evolutions outside your hunting scope"
        }
        else {
            scopeLabel.text = outsideScopeCount == 1
                ? "1 evolution is hidden because it can't be found in the games in your hunting scope."
                : "\(outsideScopeCount) evolutions are hidden because they can't be found in the games in your hunting scope."
            scopeButton.setStyledTitle("Show", typeStyle: .footnote)
            scopeButton.configuration?.image = UIImage.makeSymbol("eye", pointSize: 13, weight: .bold)
            scopeButton.accessibilityLabel = "Show evolutions outside your hunting scope"
        }
    }

    @objc fileprivate func scopeButtonPressed() {
        includesOutsideScope.toggle()
        UIView.transition(with: treeScrollView, duration: 0.2, options: .transitionCrossDissolve) {
            self.reloadTree()
        }
    }

    fileprivate func openTracker(for number: Int) {
        guard let tracker = ShinyTrackerVC(container: container, number: number) else { return }
        navigationController?.pushViewController(tracker, animated: true)
    }
}
