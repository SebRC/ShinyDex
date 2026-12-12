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
        let sceneries = OverworldSprites.findCatchSceneries(for: playback.caught.game)
        let saved = playback.settings.scenery.flatMap(OverworldSprites.Scenery.init(rawValue:)).flatMap { sceneries.contains($0) || OverworldSprites.giftSceneries.contains($0) ? $0 : nil }
        scenery = saved ?? (sceneries.contains(.route) ? .route : sceneries.first ?? .none)
        weather = playback.settings.weather.flatMap(OverworldSprites.Weather.init(rawValue:))
        style = playback.settings.style.flatMap(CatchPlaybackStyle.init(rawValue:)) ?? CatchPlaybackVC.findDefaultStyle(for: playback)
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
        let evolutionStages = playback.stages.enumerated().compactMap { index, stage -> CatchPlaybackView.Stage? in
            let formId = stage.number == caught.number ? caught.formId : nil
            guard let sheet = OverworldSprites.makeCompanionSheet(number: stage.number, formId: formId, gender: caught.gender) else { return nil }
            let evolution = index > 0 && playback.evolutions.indices.contains(index - 1) ? playback.evolutions[index - 1] : nil
            let previousName = index > 0 ? playback.stages[index - 1].name : stage.name
            return CatchPlaybackView.Stage(sheet: sheet, name: stage.name, moment: evolution.map(CatchPlaybackVC.makeMoment),
                                           momentCaption: evolution.map { CatchPlaybackVC.describe($0, evolving: previousName) })
        }
        let stages = evolutionStages.count == playback.stages.count && !evolutionStages.isEmpty
            ? evolutionStages : [CatchPlaybackView.Stage(sheet: shinySheet, name: caught.pokemonName)]
        let caughtStage = playback.stages.count == stages.count ? playback.stages.first : nil
        let regular = OverworldSprites.makeRegularCompanionSheet(number: caughtStage?.number ?? caught.number,
                                                                 formId: caughtStage?.number == caught.number || caughtStage == nil ? caught.formId : nil, gender: caught.gender)
        let regulars = style == .gift ? [regular].compactMap { $0 } : makeWildSheets(regular: regular, caughtAs: caughtStage?.number ?? caught.number)
        let sceneryArts = style == .surfing ? [OverworldSprites.makeSurfingSceneryArt(game: caught.game, scenery: findSceneryForStyle())]
            : OverworldSprites.makeSceneryArts(game: caught.game, scenery: findSceneryForStyle())
        let player = style == .surfing ? OverworldSprites.makeSurfingPlayerSheet(game: caught.game, isFemale: playback.isPlayerFemale) ?? playerSheet : playerSheet
        let burstSheets = makePhaseBurstSheets(reusing: regular, caughtAs: caughtStage?.number ?? caught.number)
        let phases = playback.settings.includesPhases ? playback.phases.enumerated().compactMap { index, phase -> CatchPlaybackView.Find? in
            guard let sheet = OverworldSprites.makeCompanionSheet(number: phase.caught.number, formId: phase.caught.formId, gender: phase.caught.gender) else { return nil }
            let ball = CatchPlaybackView.makeBallImage(named: phase.caught.isFailed ? "poke" : phase.caught.caughtBall)
            return CatchPlaybackView.Find(sheet: sheet, ball: ball, foundAt: phase.foundAt ?? 0, gotAway: phase.caught.isFailed,
                                          burst: burstSheets.indices.contains(index) ? burstSheets[index] : [])
        } : []
        let subtitle = [caught.game.displayName, caught.formattedCaughtDate].compactMap { $0 }.joined(separator: " · ")
        return CatchPlaybackView(style: style, title: caught.pokemonName, subtitle: subtitle, recap: makeRecap(), badge: makeLuckBadge(), player: player, stages: stages,
                                 shinyBall: caught.isFailed ? nil : CatchPlaybackView.makeBallImage(named: caught.caughtBall),
                                 heldBallName: caught.isFailed ? nil : caught.caughtBall, regulars: regulars,
                                 encounters: playback.totalEncounters, gotAway: caught.isFailed, phases: phases,
                                 sceneries: sceneryArts, weather: weather,
                                 opponent: regular ?? OverworldSprites.makeRegularCompanionSheet(number: CatchPlaybackVC.fallbackOpponentNumber, formId: nil, gender: nil),
                                 fishingPlayer: style == .fishing ? OverworldSprites.makeFishingPlayerSheet(game: caught.game, isFemale: playback.isPlayerFemale) : nil,
                                 headbuttTree: sceneryArts.first.flatMap(OverworldSprites.findHeadbuttTree),
                                 rock: style == .rockSmash ? OverworldSprites.makeRockSmashRockSheet(game: caught.game) : nil)
    }

    fileprivate static func findDefaultStyle(for playback: CatchPlayback) -> CatchPlaybackStyle {
        if playback.giftArea != nil && playback.encounterAreas.isEmpty {
            return .gift
        }
        switch playback.chosenAreaMethod {
        case .headbutt: return .headbutt
        case .rockSmash: return .rockSmash
        case .surfing: return .surfing
        default: return playback.isCaughtByFishing ? .fishing : .run
        }
    }

    fileprivate func findSceneryForStyle() -> OverworldSprites.Scenery {
        let catchSceneries = OverworldSprites.findCatchSceneries(for: playback.caught.game)
        switch style {
        case .gift:
            guard !OverworldSprites.giftSceneries.contains(scenery) else { return scenery }
            return OverworldSprites.findDefaultGiftScenery(for: playback.caught.game, giftArea: playback.giftArea)
        case .fishing, .surfing:
            let available = catchSceneries.filter { OverworldSprites.fishingSceneries.contains($0) }
            return available.contains(scenery) ? scenery : available.first ?? scenery
        case .rockSmash:
            guard !catchSceneries.contains(scenery) else { return scenery }
            return catchSceneries.contains(.cave) ? .cave : catchSceneries.first ?? .none
        case .run, .rain, .headbutt:
            guard !catchSceneries.contains(scenery) else { return scenery }
            return catchSceneries.contains(.route) ? .route : catchSceneries.first ?? .none
        }
    }

    fileprivate func makePhaseBurstSheets(reusing regular: OverworldSheet?, caughtAs: Int) -> [[OverworldSheet]] {
        guard style.hasPhaseBursts else { return [] }
        var sheetsByNumber = [Int: OverworldSheet]()
        if let regular = regular {
            sheetsByNumber[caughtAs] = regular
        }
        return findPhaseBursts().map { burst in
            burst.compactMap { number in
                if let known = sheetsByNumber[number] { return known }
                let sheet = OverworldSprites.makeRegularCompanionSheet(number: number, formId: nil, gender: nil)
                sheetsByNumber[number] = sheet
                return sheet
            }
        }
    }

    fileprivate func findWildEncounters() -> [Int] {
        switch style {
        case .fishing: return playback.fishingEncounters
        case .headbutt: return playback.headbutt.encounters
        case .rockSmash: return playback.rockSmash.encounters
        case .surfing: return playback.surfing.encounters
        case .run, .rain, .gift: return playback.routeEncounters
        }
    }

    fileprivate func findPhaseBursts() -> [[Int]] {
        switch style {
        case .fishing: return playback.fishingPhaseBursts
        case .headbutt: return playback.headbutt.phaseBursts
        case .rockSmash: return playback.rockSmash.phaseBursts
        case .surfing: return playback.surfing.phaseBursts
        case .run, .rain, .gift: return []
        }
    }

    fileprivate func makeWildSheets(regular: OverworldSheet?, caughtAs: Int) -> [OverworldSheet] {
        let fallback = regular.map { [$0] } ?? []
        let styleEncounters = findWildEncounters()
        let encounters = styleEncounters.isEmpty ? playback.routeEncounters : styleEncounters
        guard !encounters.isEmpty else { return fallback }
        var sheetsByNumber = [Int: OverworldSheet]()
        if let regular = regular {
            sheetsByNumber[caughtAs] = regular
        }
        let sheets = encounters.compactMap { number -> OverworldSheet? in
            if let known = sheetsByNumber[number] { return known }
            let sheet = OverworldSprites.makeRegularCompanionSheet(number: number, formId: nil, gender: nil)
            sheetsByNumber[number] = sheet
            return sheet
        }
        return sheets.isEmpty ? fallback : sheets
    }

    // MARK: Evolution moments

    fileprivate static let fallbackOpponentNumber = 18

    fileprivate static func makeItemImage(_ id: String?) -> UIImage? {
        return id.flatMap { UIImage(named: "item-\($0)") }
    }

    fileprivate static func makeMoment(_ evolution: CatchPlayback.Evolution) -> CatchPlaybackView.EvolutionMoment {
        switch evolution.kind {
        case .item: return .useItem(makeItemImage(evolution.itemId))
        case .heldItem: return .battle(heldItem: makeItemImage(evolution.itemId))
        case .friendship: return .friendship
        case .trade: return .trade(heldItem: makeItemImage(evolution.itemId))
        case .level, .other: return .battle(heldItem: nil)
        }
    }

    fileprivate static func describe(_ evolution: CatchPlayback.Evolution, evolving name: String) -> String {
        let time = evolution.timeOfDay.map { $0 == "night" ? " at night" : ($0 == "day" ? " during the day" : " at \($0)") } ?? ""
        let item = evolution.itemName.map { "\(makeArticle(for: $0)) \($0)" }
        let detail = evolution.detail.map { " \($0)" } ?? ""
        switch evolution.kind {
        case .item:
            return "You used \(item ?? "an item") on \(name)!"
        case .heldItem:
            return "\(name) leveled up holding \(item ?? "an item")\(time)!"
        case .friendship:
            return "\(name) became very friendly with you\(time)!"
        case .trade:
            return item.map { "\(name) was traded holding \($0)!" } ?? "\(name) was traded!"
        case .level:
            return evolution.level.map { "\(name) grew to Lv. \($0)\(detail)\(time)!" } ?? "\(name) leveled up\(detail)\(time)!"
        case .other:
            return evolution.detail == nil ? "\(name) is ready to evolve!" : "\(name) leveled up\(detail)\(time)!"
        }
    }

    fileprivate static func makeArticle(for word: String) -> String {
        return "AEIOU".contains(word.prefix(1).uppercased()) ? "an" : "a"
    }

    fileprivate func makeRecap() -> String {
        let caught = playback.caught
        let encounters = playback.totalEncounters == 1 ? "1 encounter" : "\(playback.totalEncounters.grouped) encounters"
        let caughtAs = playback.stages.count > 1 ? playback.stages.first.map { " as a \($0.name)" } ?? "" : ""
        let outcome = caught.isFailed ? "Got away after \(encounters)" : "Caught\(caughtAs) in a \(caught.ballName) after \(encounters)"
        let evolution = playback.stages.count > 1 ? ["Evolved into \(caught.pokemonName)"] : []
        let fled = playback.phases.filter { $0.caught.isFailed }.count
        let phases = (playback.phases.count == 1 ? "1 phase before this catch" : "\(playback.phases.count) phases before this catch") + (fled > 0 ? ", \(fled) got away" : "")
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
                                        scenery: findSceneryForStyle(), weather: weather, showsCrown: false, style: style, encounterArea: playback.settings.encounterArea,
                                        technique: playback.settings.technique.flatMap(EncounterArea.Technique.init(rawValue:)))
        let options = PlaybackSettingsOptions(games: [playback.caught.game], canChoosePhases: !playback.phases.isEmpty, canShowTargetsOnly: true, canShowCrown: false,
                                              encounterAreas: playback.encounterAreas, includesTour: false)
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
        let saved = CatchPlaybackSettings(scenery: scenery.rawValue, weather: weather?.rawValue, includesPhases: settings.includesPhases, style: style.rawValue,
                                          encounterArea: settings.encounterArea, technique: settings.technique?.rawValue)
        container.saveCatchPlaybackSettings.handle(SaveCatchPlaybackSettingsCommand(catchId: catchId, settings: saved))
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
        let progressAlert = UIAlertController(title: "Making \(format.title)", message: "0%", preferredStyle: .alert)
        present(progressAlert, animated: true)
        let exporter = PlaybackExporter(scene: recording, format: format, fileName: playback.caught.pokemonName, onProgress: { progress in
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
