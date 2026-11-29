import UIKit

final class CatchPlaybackVC: UIViewController {
    fileprivate let container: AppContainer
    fileprivate let catchId: CatchID
    fileprivate var playback: CatchPlayback
    fileprivate var scenery: OverworldSprites.Scenery
    fileprivate var weather: OverworldSprites.Weather?
    fileprivate var style: CatchPlaybackStyle
    fileprivate var scene: CatchPlaybackView?
    fileprivate var hasAppeared = false
    fileprivate var exporter: PlaybackExporter?
    fileprivate lazy var shareButton: UIBarButtonItem = {
        let button = UIBarButtonItem(image: UIImage(systemName: "square.and.arrow.up"), menu: makeShareMenu())
        button.accessibilityLabel = "Share"
        return button
    }()
    fileprivate lazy var settingsButton: UIBarButtonItem = {
        let button = UIBarButtonItem(image: UIImage(systemName: "slider.horizontal.3"), style: .plain, target: self, action: #selector(settingsPressed))
        button.accessibilityLabel = "Playback settings"
        return button
    }()
    fileprivate lazy var replayButton: UIBarButtonItem = {
        let button = UIBarButtonItem(image: UIImage(systemName: "arrow.counterclockwise"), style: .plain, target: self, action: #selector(replayPressed))
        button.accessibilityLabel = "Replay"
        return button
    }()

    static func canPlay(_ caught: CatchSummary) -> Bool {
        return OverworldSprites.makePlayerSheet(game: caught.game, isFemale: false) != nil
            && OverworldSprites.makeCompanionSheet(number: caught.number, formId: caught.formId, gender: caught.gender) != nil
    }

    init?(container: AppContainer, catchId: CatchID) {
        guard let playback = container.getCatchPlayback.handle(GetCatchPlaybackQuery(catchId: catchId)), CatchPlaybackVC.canPlay(playback.caught) else { return nil }
        self.container = container
        self.catchId = catchId
        self.playback = playback
        let sceneries = OverworldSprites.findSceneries(for: playback.caught.game)
        let saved = playback.settings.scenery.flatMap(OverworldSprites.Scenery.init(rawValue:)).flatMap { sceneries.contains($0) ? $0 : nil }
        scenery = saved ?? (sceneries.contains(.route) ? .route : sceneries.first ?? .none)
        weather = playback.settings.weather.flatMap(OverworldSprites.Weather.init(rawValue:))
        style = playback.settings.style.flatMap(CatchPlaybackStyle.init(rawValue:)) ?? .run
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
        navigationItem.rightBarButtonItems = [settingsButton, shareButton, replayButton]
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(scenePressed)))
        buildScene()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasAppeared else { return }
        hasAppeared = true
        scene?.play()
    }

    fileprivate func buildScene() {
        scene?.removeFromSuperview()
        shareButton.isEnabled = false
        guard let scene = makeSceneView() else { return }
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

    fileprivate func makeSceneView() -> CatchPlaybackView? {
        let caught = playback.caught
        guard let playerSheet = OverworldSprites.makePlayerSheet(game: caught.game, isFemale: playback.isPlayerFemale),
              let shinySheet = OverworldSprites.makeCompanionSheet(number: caught.number, formId: caught.formId, gender: caught.gender) else { return nil }
        let evolutionStages = playback.stages.compactMap { stage -> CatchPlaybackView.Stage? in
            let formId = stage.number == caught.number ? caught.formId : nil
            return OverworldSprites.makeCompanionSheet(number: stage.number, formId: formId, gender: caught.gender).map { CatchPlaybackView.Stage(sheet: $0, name: stage.name) }
        }
        let stages = evolutionStages.count == playback.stages.count && !evolutionStages.isEmpty
            ? evolutionStages : [CatchPlaybackView.Stage(sheet: shinySheet, name: caught.pokemonName)]
        let caughtStage = playback.stages.count == stages.count ? playback.stages.first : nil
        let regular = OverworldSprites.makeRegularCompanionSheet(number: caughtStage?.number ?? caught.number,
                                                                 formId: caughtStage?.number == caught.number || caughtStage == nil ? caught.formId : nil, gender: caught.gender)
        let phases = playback.settings.includesPhases ? playback.phases.compactMap { phase -> CatchPlaybackView.Find? in
            guard let sheet = OverworldSprites.makeCompanionSheet(number: phase.caught.number, formId: phase.caught.formId, gender: phase.caught.gender) else { return nil }
            let ball = CatchPlaybackView.makeBallImage(named: phase.caught.isFailed ? "poke" : phase.caught.caughtBall)
            return CatchPlaybackView.Find(sheet: sheet, ball: ball, foundAt: phase.foundAt ?? 0, gotAway: phase.caught.isFailed)
        } : []
        let subtitle = [caught.game.displayName, caught.formattedCaughtDate].compactMap { $0 }.joined(separator: " · ")
        return CatchPlaybackView(style: style, title: caught.pokemonName, subtitle: subtitle, recap: makeRecap(), badge: makeLuckBadge(), player: playerSheet, stages: stages,
                                 shinyBall: caught.isFailed ? nil : CatchPlaybackView.makeBallImage(named: caught.caughtBall),
                                 heldBallName: caught.isFailed ? nil : caught.caughtBall, regular: regular,
                                 encounters: playback.totalEncounters, gotAway: caught.isFailed, phases: phases,
                                 sceneries: OverworldSprites.makeSceneryArts(game: caught.game, scenery: scenery), weather: weather)
    }

    fileprivate func makeRecap() -> String {
        let caught = playback.caught
        let encounters = playback.totalEncounters == 1 ? "1 encounter" : "\(playback.totalEncounters.grouped) encounters"
        let caughtAs = playback.stages.count > 1 ? playback.stages.first.map { " as a \($0.name)" } ?? "" : ""
        let outcome = caught.isFailed ? "Got away after \(encounters)" : "Caught\(caughtAs) in a \(caught.ballName) after \(encounters)"
        let evolution = playback.stages.count > 1 ? ["Evolved into \(caught.pokemonName)"] : []
        let fled = playback.phases.filter { $0.caught.isFailed }.count
        let phases = (playback.phases.count == 1 ? "1 phase along the way" : "\(playback.phases.count) phases along the way") + (fled > 0 ? ", \(fled) got away" : "")
        return ([outcome] + evolution + (playback.phases.isEmpty ? [] : [phases])).joined(separator: "\n")
    }

    fileprivate func makeLuckBadge() -> CatchPlaybackView.Badge? {
        guard let chance = playback.chanceOfFindingSooner else { return nil }
        return CatchPlaybackView.Badge(text: "\(CatchLuckText.summarize(chanceOfFindingSooner: chance)) of hunts", isHighlighted: chance <= 50)
    }

    fileprivate func replay() {
        buildScene()
        scene?.play()
    }

    @objc fileprivate func settingsPressed() {
        let settings = PlaybackSettings(game: playback.caught.game, isPlayerFemale: playback.isPlayerFemale, includesPhases: playback.settings.includesPhases,
                                        scenery: scenery, weather: weather, showsCrown: false, style: style)
        let options = PlaybackSettingsOptions(games: [playback.caught.game], canChoosePhases: !playback.phases.isEmpty, canShowTargetsOnly: true, canShowCrown: false)
        let settingsVC = PlaybackSettingsVC(settings: settings, options: options)
        settingsVC.onFinish = { [weak self] updated in
            guard updated != settings else { return }
            self?.apply(updated)
        }
        let navigation = ShinyNavigationController(rootViewController: settingsVC)
        navigation.sheetPresentationController?.prefersGrabberVisible = true
        present(navigation, animated: true)
    }

    fileprivate func apply(_ settings: PlaybackSettings) {
        if settings.isPlayerFemale != playback.isPlayerFemale {
            container.choosePlaybackPlayer.handle(ChoosePlaybackPlayerCommand(isFemale: settings.isPlayerFemale))
        }
        scenery = settings.scenery
        weather = settings.weather
        style = settings.style ?? style
        let saved = CatchPlaybackSettings(scenery: scenery.rawValue, weather: weather?.rawValue, includesPhases: settings.includesPhases, style: style.rawValue)
        container.saveCatchPlaybackSettings.handle(SaveCatchPlaybackSettingsCommand(settings: saved))
        if let updated = container.getCatchPlayback.handle(GetCatchPlaybackQuery(catchId: catchId)) {
            playback = updated
        }
        replay()
    }

    @objc fileprivate func replayPressed() {
        replay()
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
        guard exporter == nil, let visible = scene, let recording = makeSceneView() else { return }
        recording.frame = visible.bounds
        let progressAlert = UIAlertController(title: format == .video ? "Making video" : "Making GIF", message: "0%", preferredStyle: .alert)
        present(progressAlert, animated: true)
        let exporter = PlaybackExporter(scene: recording, format: format, fileName: playback.caught.pokemonName, onProgress: { progress in
            progressAlert.message = "\(Int((progress * 100).rounded()))%"
        }, onFinish: { [weak self] url in
            self?.exporter = nil
            progressAlert.dismiss(animated: true) {
                guard let self = self else { return }
                guard let url = url else {
                    self.presentExportFailure()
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

    fileprivate func presentExportFailure() {
        let alert = UIAlertController(title: "Couldn't make the file", message: "Try again in a moment.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
