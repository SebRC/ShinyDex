import UIKit

final class BingoPlaybackVC: UIViewController {
    fileprivate let replay: BingoReplay
    fileprivate var scene: BingoPlaybackView?
    fileprivate var hasAppeared = false
    fileprivate var exporter: PlaybackExporter?
    fileprivate lazy var shareButton: UIBarButtonItem = {
        let button = UIBarButtonItem(image: UIImage(systemName: "square.and.arrow.up"), menu: makeShareMenu())
        button.accessibilityLabel = "Share"
        return button
    }()
    fileprivate lazy var replayButton: UIBarButtonItem = {
        let button = UIBarButtonItem(image: UIImage(systemName: "arrow.counterclockwise"), style: .plain, target: self, action: #selector(replayPressed))
        button.accessibilityLabel = "Replay"
        return button
    }()

    static func canPlay(_ board: BingoBoardDetails) -> Bool {
        return board.obtainedCount > 0
    }

    init?(container: AppContainer, boardId: BingoBoardID) {
        guard let replay = container.getBingoReplay.handle(GetBingoReplayQuery(boardId: boardId)), !replay.finds.isEmpty else { return nil }
        self.replay = replay
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Color.background
        title = "Playback"
        let closeButton = UIBarButtonItem(image: UIImage(systemName: "xmark"), style: .plain, target: self, action: #selector(closePressed))
        closeButton.accessibilityLabel = "Close"
        navigationItem.leftBarButtonItem = closeButton
        navigationItem.rightBarButtonItems = [shareButton, replayButton]
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(scenePressed)))
        buildScene()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasAppeared else { return }
        hasAppeared = true
        startScene()
    }

    fileprivate func buildScene() {
        scene?.removeFromSuperview()
        shareButton.isEnabled = false
        let scene = makeSceneView()
        scene.onFinished = { [weak self] in
            self?.shareButton.isEnabled = true
        }
        view.addAutoLayoutSubviews(scene)
        NSLayoutConstraint.activate([
            scene.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scene.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scene.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scene.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
        self.scene = scene
    }

    fileprivate func makeSceneView() -> BingoPlaybackView {
        let squares = replay.squares.map { square in
            BingoPlaybackView.Square(sprite: square.pokemonName.flatMap { PokemonSprites.makeImage(pokemonName: $0, formId: square.formId) })
        }
        let luckiestFind = replay.finds.filter { $0.caught.encounters > 0 }.min { $0.caught.encounters < $1.caught.encounters }
        let luckiest = luckiestFind?.index
        let finds = replay.finds.map { find in
            BingoPlaybackView.Find(squareIndex: find.index, caption: BingoPlaybackVC.makeCaption(for: find.caught), completedLines: find.completedLines,
                                   completesBoard: find.completesBoard, encounters: find.caught.encounters, isLuckiest: find.index == luckiest)
        }
        let recap = luckiestFind.map { find -> String in
            let encounters = find.caught.encounters == 1 ? "1 encounter" : "\(find.caught.encounters.grouped) encounters"
            return "Luckiest catch: \(find.caught.nickname ?? find.caught.speciesTitle) in \(encounters)"
        }
        return BingoPlaybackView(title: replay.boardName, subtitle: makeSubtitle(), side: replay.size.rawValue, squares: squares, finds: finds, recap: recap)
    }

    fileprivate static func makeCaption(for caught: CatchSummary) -> String {
        let encounters = caught.encounters > 0 ? (caught.encounters == 1 ? "1 encounter" : "\(caught.encounters.grouped) encounters") : nil
        return [caught.speciesTitle, caught.formattedCaughtDate, encounters].compactMap { $0 }.joined(separator: " · ")
    }

    fileprivate func makeSubtitle() -> String {
        let found = "\(replay.finds.count) of \(replay.squares.count) found"
        if replay.finds.last?.completesBoard == true {
            return "\(found) · Blackout"
        }
        let lines = replay.completedLineCount
        guard lines > 0 else { return found }
        return "\(found) · \(lines == 1 ? "1 line" : "\(lines) lines")"
    }

    fileprivate func startScene() {
        if UIAccessibility.isReduceMotionEnabled {
            scene?.skipToEnd()
        } else {
            scene?.play()
        }
    }

    @objc fileprivate func replayPressed() {
        buildScene()
        startScene()
    }

    @objc fileprivate func scenePressed() {
        scene?.skipToEnd()
    }

    @objc fileprivate func closePressed() {
        dismiss(animated: true)
    }

    // MARK: Sharing

    fileprivate func makeShareMenu() -> UIMenu {
        return UIMenu(children: [
            UIAction(title: "Image", image: UIImage(systemName: "photo")) { [weak self] _ in self?.shareImage() },
            UIAction(title: "Video", image: UIImage(systemName: "film")) { [weak self] _ in self?.export(.video) },
            UIAction(title: "GIF", image: UIImage(systemName: "photo.stack")) { [weak self] _ in self?.export(.gif) }
        ])
    }

    fileprivate func shareImage() {
        guard let scene = scene else { return }
        presentShareSheet(with: scene.renderImage())
    }

    fileprivate func export(_ format: PlaybackExporter.Format) {
        guard exporter == nil, let visible = scene else { return }
        let recording = makeSceneView()
        recording.frame = visible.bounds
        let progressAlert = UIAlertController(title: "Making \(format.title)", message: "0%", preferredStyle: .alert)
        present(progressAlert, animated: true)
        let exporter = PlaybackExporter(scene: recording, format: format, fileName: replay.boardName, onProgress: { progress in
            progressAlert.message = "\(Int((progress * 100).rounded()))%"
        }, onFinish: { [weak self] url in
            self?.exporter = nil
            progressAlert.dismiss(animated: true) {
                guard let self = self else { return }
                guard let url = url else {
                    self.presentExportFailure(for: format)
                    return
                }
                self.presentShareSheet(with: url)
            }
        })
        self.exporter = exporter
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            exporter.start()
        }
    }

    fileprivate func presentShareSheet(with item: Any) {
        let shareSheet = UIActivityViewController(activityItems: [item], applicationActivities: nil)
        shareSheet.popoverPresentationController?.barButtonItem = shareButton
        present(shareSheet, animated: true)
    }

    fileprivate func presentExportFailure(for format: PlaybackExporter.Format) {
        let alert = UIAlertController(title: "Couldn't make the \(format.title)", message: "Try again in a moment.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
