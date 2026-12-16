import UIKit

final class JourneyPlaybackVC: UIViewController {
    fileprivate let container: AppContainer
    fileprivate let journeyId: JourneyID
    fileprivate var playback: JourneyPlayback
    fileprivate var game: Games
    fileprivate var scene: JourneyPlaybackView?
    fileprivate var hasAppeared = false
    fileprivate var scenery = OverworldSprites.Scenery.none
    fileprivate var showsCrown = true
    fileprivate var weather: OverworldSprites.Weather?
    fileprivate let hasPhases: Bool
    fileprivate let canShowTargetsOnly: Bool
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

    init?(container: AppContainer, journeyId: JourneyID) {
        guard let fullPlayback = container.getJourneyPlayback.handle(GetJourneyPlaybackQuery(journeyId: journeyId)) else { return nil }
        let saved = container.getJourneyPlaybackSettings.handle(GetJourneyPlaybackSettingsQuery(journeyId: journeyId))
        let targetsOnlyPlayback = container.getJourneyPlayback.handle(GetJourneyPlaybackQuery(journeyId: journeyId, includesPhases: false))
        let playback = saved.includesPhases ? fullPlayback : targetsOnlyPlayback ?? fullPlayback
        guard let defaultGame = playback.games.first else { return nil }
        let game = saved.game.flatMap { playback.games.contains($0) ? $0 : nil } ?? defaultGame
        let sceneries = OverworldSprites.findSceneries(for: game)
        self.container = container
        self.journeyId = journeyId
        self.playback = playback
        self.game = game
        hasPhases = fullPlayback.phaseCount > 0
        scenery = saved.scenery.flatMap(OverworldSprites.Scenery.init(rawValue:)).flatMap { sceneries.contains($0) ? $0 : nil } ?? sceneries.first ?? .none
        weather = saved.weather.flatMap(OverworldSprites.Weather.init(rawValue:))
        showsCrown = saved.showsCrown
        canShowTargetsOnly = targetsOnlyPlayback != nil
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
        startScene()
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

    fileprivate func makeSceneView() -> JourneyPlaybackView? {
        guard let playerSheet = OverworldSprites.makePlayerSheet(game: game, isFemale: playback.isPlayerFemale) else { return nil }
        let days = playback.dayNumbers.count == playback.companions.count ? playback.dayNumbers : playback.companions.map { _ in nil }
        let companions = zip(playback.companions, days).compactMap { caught, day -> JourneyPlaybackView.Companion? in
            guard let sheet = OverworldSprites.makeCompanionSheet(number: caught.number, formId: caught.formId, gender: caught.gender) else { return nil }
            let encounters = caught.encounters > 0 ? (caught.encounters == 1 ? "1 encounter" : "\(caught.encounters.grouped) encounters") : nil
            return JourneyPlaybackView.Companion(sheet: sheet, caption: [caught.speciesTitle, caught.formattedCaughtDate, encounters].compactMap { $0 }.joined(separator: " · "),
                                                 encounters: caught.encounters, day: day, ball: CatchPlaybackView.makeBallImage(named: caught.caughtBall),
                                                 isLuckiest: showsCrown && caught.id == playback.luckiestFind?.catchId)
        }
        let shinyCount = companions.count == 1 ? "1 shiny" : "\(companions.count) shinies"
        let duration = playback.totalDays.map { $0 == 1 ? "1 day" : "\($0.grouped) days" }
        let subtitle = [shinyCount, game.displayName, duration].compactMap { $0 }.joined(separator: " · ")
        return JourneyPlaybackView(title: playback.journeyName, subtitle: subtitle, player: playerSheet, companions: companions, recap: makeRecap(),
                                   startDate: playback.startDate, sceneries: OverworldSprites.makeSceneryArts(game: game, scenery: scenery), weather: weather)
    }

    fileprivate func makeRecap() -> String? {
        let lines = [makeLuckiestLine(), makeTallyLine(), makeProgressLine()].compactMap { $0 }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    fileprivate func makeLuckiestLine() -> String? {
        guard let luckiest = playback.luckiestFind, let caught = playback.companions.first(where: { $0.id == luckiest.catchId }) else { return nil }
        let luckierThan = CatchLuckText.formatPercent(100 - luckiest.chanceOfFindingSooner)
        return "Luckiest catch: \(caught.nickname ?? caught.speciesTitle), luckier than \(luckierThan)"
    }

    fileprivate func makeTallyLine() -> String? {
        let phases = playback.phaseCount == 0 ? nil : (playback.phaseCount == 1 ? "1 phase" : "\(playback.phaseCount) phases")
        let average = playback.averageEncounters.map { "\($0.grouped) encounters per shiny" }
        let parts = [phases, average].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    fileprivate func makeProgressLine() -> String? {
        guard playback.targetCount > playback.caughtTargetCount else { return nil }
        return "\(playback.caughtTargetCount) of \(playback.targetCount) caught so far"
    }

    fileprivate func startScene() {
        if UIAccessibility.isReduceMotionEnabled {
            scene?.skipToEnd()
        } else {
            scene?.play()
        }
    }

    fileprivate func replay() {
        buildScene()
        startScene()
    }

    @objc fileprivate func settingsPressed() {
        let settings = PlaybackSettings(game: game, isPlayerFemale: playback.isPlayerFemale, includesPhases: playback.includesPhases, scenery: scenery,
                                        weather: weather, showsCrown: showsCrown)
        var options = PlaybackSettingsOptions(games: playback.games, canChoosePhases: hasPhases, canShowTargetsOnly: canShowTargetsOnly,
                                              canShowCrown: playback.luckiestFind != nil)
        options.canChoosePlayer = !playback.isPlayerFromSaveFile
        let settingsVC = PlaybackSettingsVC(settings: settings, options: options)
        settingsVC.onFinish = { [weak self] updated in
            guard updated != settings else { return }
            self?.apply(updated)
        }
        let navigation = ShinyNavigationController(rootViewController: settingsVC)
        navigation.sheetPresentationController?.prefersGrabberVisible = true
        present(navigation, animated: true)
    }

    @objc fileprivate func replayPressed() {
        replay()
    }

    fileprivate func apply(_ settings: PlaybackSettings) {
        if settings.isPlayerFemale != playback.isPlayerFemale {
            container.choosePlaybackPlayer.handle(ChoosePlaybackPlayerCommand(isFemale: settings.isPlayerFemale))
        }
        game = settings.game
        scenery = settings.scenery
        weather = settings.weather
        showsCrown = settings.showsCrown
        reloadPlayback(includingPhases: settings.includesPhases)
        saveSettings()
        AchievementAnnouncer.announceNewUnlocks(using: container)
    }

    fileprivate func saveSettings() {
        let settings = JourneyPlaybackSettings(game: game, scenery: scenery.rawValue, weather: weather?.rawValue, showsCrown: showsCrown,
                                               includesPhases: playback.includesPhases)
        container.saveJourneyPlaybackSettings.handle(SaveJourneyPlaybackSettingsCommand(journeyId: journeyId, settings: settings))
    }

    fileprivate func reloadPlayback(includingPhases includesPhases: Bool) {
        if let updated = container.getJourneyPlayback.handle(GetJourneyPlaybackQuery(journeyId: journeyId, includesPhases: includesPhases)) {
            playback = updated
        }
        if !playback.games.contains(game), let first = playback.games.first {
            game = first
            let sceneries = OverworldSprites.findSceneries(for: first)
            if !sceneries.contains(scenery) {
                scenery = sceneries.first ?? .none
            }
        }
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
        let progressAlert = UIAlertController(title: "Making \(format.title)", message: "0%", preferredStyle: .alert)
        present(progressAlert, animated: true)
        let exporter = PlaybackExporter(scene: recording, format: format, fileName: playback.journeyName, onProgress: { progress in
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
