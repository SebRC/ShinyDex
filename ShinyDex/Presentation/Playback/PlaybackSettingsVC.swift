import UIKit

struct PlaybackSettings: Equatable {
    var game: Games
    var isPlayerFemale: Bool
    var includesPhases: Bool
    var scenery: OverworldSprites.Scenery
    var weather: OverworldSprites.Weather?
    var showsCrown: Bool
    var style: CatchPlaybackStyle? = nil
    var encounterArea: String? = nil
    var technique: EncounterArea.Technique? = nil
}

struct PlaybackSettingsOptions {
    let games: [Games]
    let canChoosePhases: Bool
    let canShowTargetsOnly: Bool
    let canShowCrown: Bool
    var encounterAreas: [EncounterArea] = []
    var includesTour = true
    var canChoosePlayer = true
}

final class PlaybackSettingsVC: UIViewController {
    var onFinish: ((PlaybackSettings) -> Void)?

    fileprivate var settings: PlaybackSettings
    fileprivate let options: PlaybackSettingsOptions
    fileprivate let scrollView = UIScrollView()
    fileprivate let stack = UIStackView()
    fileprivate var builtWidth: CGFloat = 0
    fileprivate let columns = 2
    fileprivate let sceneryPreviewScale: CGFloat = 1
    fileprivate let playerPreviewScale: CGFloat = 2

    init(settings: PlaybackSettings, options: PlaybackSettingsOptions) {
        self.settings = settings
        self.options = options
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Color.background
        title = "Playback Settings"
        navigationItem.largeTitleDisplayMode = .never
        let closeButton = UIBarButtonItem(image: UIImage(systemName: "xmark"), style: .plain, target: self, action: #selector(closePressed))
        closeButton.accessibilityLabel = "Close"
        navigationItem.rightBarButtonItem = closeButton
        stack.axis = .vertical
        stack.spacing = Spacing.extraLarge
        scrollView.alwaysBounceVertical = true
        view.addAutoLayoutSubviews(scrollView)
        scrollView.addAutoLayoutSubviews(stack)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.large),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: Spacing.screenMargin),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -Spacing.screenMargin),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.extraLarge)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard view.bounds.width != builtWidth else { return }
        builtWidth = view.bounds.width
        rebuildSections()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard navigationController?.isBeingDismissed ?? isBeingDismissed else { return }
        onFinish?(settings)
    }

    // MARK: Sections

    fileprivate func rebuildSections() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let sceneries = findSceneries(for: settings.game)
        if let style = settings.style {
            addSection("Style", content: makeStyleControl(selecting: style))
        }
        if settings.style != nil, settings.style != .gift, let area = findChosenArea() {
            addSection("Encounters", content: makeEncountersCard(for: area))
        }
        if options.canChoosePhases && settings.style != .gift {
            addSection("Shinies", content: makePhasesControl())
        }
        if !sceneries.isEmpty {
            addSection("Scenery", content: makeGrid(sceneries.map { scenery in
                makeTile(title: scenery.title, sceneries: makeSceneryArts(for: scenery, in: settings.game), isSelected: scenery == settings.scenery) {
                    $0.scenery = scenery
                }
            }))
        }
        let weathers: [OverworldSprites.Weather?] = [nil] + OverworldSprites.Weather.allCases
        addSection("Weather", content: makeGrid(weathers.map { weather in
            makeTile(title: weather?.title ?? "Scenery Default", weather: weather, isSelected: weather == settings.weather) { $0.weather = weather }
        }))
        if options.canChoosePlayer {
            addSection("Player", content: makeGrid([false, true].map { isFemale in
                makeTile(title: isFemale ? "Girl" : "Boy", isPlayerFemale: isFemale, pixelScale: playerPreviewScale, isSelected: isFemale == settings.isPlayerFemale) { $0.isPlayerFemale = isFemale }
            }))
        }
        if options.games.count > 1 {
            addSection("Game", content: makeGrid(options.games.map { game in
                makeTile(title: game.displayName, game: game, pixelScale: playerPreviewScale, isSelected: game == settings.game) { $0.game = game }
            }))
        }
        if options.canShowCrown {
            addSection("Extras", content: makeCrownRow())
        }
    }

    fileprivate func addSection(_ title: String, content: UIView) {
        let section = UIStackView(arrangedSubviews: [SectionHeaderLabel(text: title, horizontalInset: 0), content])
        section.axis = .vertical
        section.spacing = Spacing.small
        stack.addArrangedSubview(section)
    }

    fileprivate func makeGrid(_ tiles: [UIView]) -> UIView {
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = Spacing.large
        for start in stride(from: 0, to: tiles.count, by: columns) {
            let rowTiles = Array(tiles[start..<min(start + columns, tiles.count)])
            let row = UIStackView(arrangedSubviews: rowTiles + (0..<(columns - rowTiles.count)).map { _ in UIView() })
            row.axis = .horizontal
            row.alignment = .top
            row.distribution = .fillEqually
            row.spacing = Spacing.medium
            grid.addArrangedSubview(row)
        }
        return grid
    }

    fileprivate func makeTile(title: String, sceneries: [OverworldSprites.SceneryArt]? = nil, weather: OverworldSprites.Weather?? = nil, isPlayerFemale: Bool? = nil,
                              game: Games? = nil, pixelScale: CGFloat? = nil, isSelected: Bool, change: @escaping (inout PlaybackSettings) -> Void) -> UIView {
        let previewGame = game ?? settings.game
        let previewScenery = findSceneries(for: previewGame).contains(settings.scenery) ? settings.scenery : findSceneries(for: previewGame).first ?? .none
        let previewSceneries = sceneries ?? Array(makeSceneryArts(for: previewScenery, in: previewGame).prefix(1))
        let previewWeather = (weather ?? settings.weather) ?? previewSceneries.first?.weather ?? .clear
        let player = makePlayerSheet(game: previewGame, isFemale: isPlayerFemale ?? settings.isPlayerFemale)
        let image = PlaybackPreview.makeImage(sceneries: previewSceneries, weather: previewWeather, player: player, size: findTileImageSize(),
                                             pixelScale: pixelScale ?? sceneryPreviewScale, traits: traitCollection)
        let tile = PlaybackOptionTile(title: title, image: image)
        tile.isSelected = isSelected
        tile.addAction(UIAction { [weak self] _ in self?.update(change) }, for: .touchUpInside)
        return tile
    }

    fileprivate func makePlayerSheet(game: Games, isFemale: Bool) -> OverworldSheet? {
        guard settings.style == .surfing else { return OverworldSprites.makePlayerSheet(game: game, isFemale: isFemale) }
        return OverworldSprites.makeSurfingPlayerSheet(game: game, isFemale: isFemale)
    }

    fileprivate func findTileImageSize() -> CGSize {
        let available = builtWidth - Spacing.screenMargin * 2 - Spacing.medium * CGFloat(columns - 1)
        let width = (available / CGFloat(columns)).rounded(.down)
        return CGSize(width: width, height: (width * PlaybackOptionTile.imageAspectRatio).rounded())
    }

    fileprivate func makeStyleControl(selecting style: CatchPlaybackStyle) -> UIView {
        let actions = CatchPlaybackStyle.allCases.map { option in
            MenuCard.makeAction(title: option.title, subtitle: nil, isSelected: option == style) { [weak self] in
                self?.update { $0.style = option }
            }
        }
        return MenuCard.make(rows: [MenuCard.Row(title: "Replay", value: style.title, menu: UIMenu(children: actions))])
    }

    fileprivate func makePhasesControl() -> UIView {
        let control = UISegmentedControl(items: ["Targets and Phases", "Targets Only"])
        control.selectedSegmentIndex = settings.includesPhases ? 0 : 1
        control.setEnabled(options.canShowTargetsOnly, forSegmentAt: 1)
        control.addAction(UIAction { [weak self, weak control] _ in
            guard let control = control else { return }
            self?.update { $0.includesPhases = control.selectedSegmentIndex == 0 }
        }, for: .valueChanged)
        return control
    }

    fileprivate func findSceneries(for game: Games) -> [OverworldSprites.Scenery] {
        guard settings.style != .gift else { return OverworldSprites.giftSceneries }
        let sceneries = options.includesTour ? OverworldSprites.findSceneries(for: game) : OverworldSprites.findCatchSceneries(for: game)
        switch settings.style {
        case .fishing: return sceneries.filter { OverworldSprites.fishingSceneries.contains($0) }
        case .surfing: return sceneries.filter { OverworldSprites.surfingSceneries.contains($0) }
        default: return sceneries
        }
    }

    fileprivate func makeSceneryArts(for scenery: OverworldSprites.Scenery, in game: Games) -> [OverworldSprites.SceneryArt] {
        guard settings.style == .surfing else { return OverworldSprites.makeSceneryArts(game: game, scenery: scenery) }
        return [OverworldSprites.makeSurfingSceneryArt(game: game, scenery: scenery)]
    }

    fileprivate func findChosenArea() -> EncounterArea? {
        return options.encounterAreas.first { $0.id == settings.encounterArea } ?? options.encounterAreas.first
    }

    fileprivate func makeEncountersCard(for chosen: EncounterArea) -> UIView {
        let areaActions = options.encounterAreas.map { area in
            MenuCard.makeAction(title: area.title, subtitle: "\(area.method) · \(area.ratePercent)%", isSelected: area.id == chosen.id) { [weak self] in
                self?.update { $0.encounterArea = area.id }
            }
        }
        var rows = [MenuCard.Row(title: "Area", value: chosen.title, menu: UIMenu(children: areaActions))]
        if !chosen.techniques.isEmpty {
            let chosenTechnique = chosen.techniques.first { $0.technique == settings.technique }
            let noneAction = MenuCard.makeAction(title: "No Technique", subtitle: "\(chosen.ratePercent)%", isSelected: chosenTechnique == nil) { [weak self] in
                self?.update { $0.technique = nil }
            }
            let techniqueActions = chosen.techniques.map { option in
                MenuCard.makeAction(title: option.technique.title, subtitle: option.subtitle, isSelected: option.technique == settings.technique) { [weak self] in
                    self?.update { $0.technique = option.technique }
                }
            }
            rows.append(MenuCard.Row(title: "Technique", value: chosenTechnique?.technique.title ?? "None", menu: UIMenu(children: [noneAction] + techniqueActions)))
        }
        return MenuCard.make(rows: rows)
    }

    fileprivate func makeCrownRow() -> UIView {
        let row = UIView()
        row.backgroundColor = Color.surface
        row.layer.cornerRadius = CornerRadius.standard
        row.layer.cornerCurve = .continuous
        let icon = UIImageView(image: UIImage(systemName: "crown"))
        icon.tintColor = Color.accent
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(font: UIFont.make(.body, weight: .semibold))
        icon.setContentHuggingPriority(.required, for: .horizontal)
        let label = UILabel(style: .body, weight: .regular, color: Color.textPrimary)
        label.text = "Crown on luckiest find"
        label.numberOfLines = 0
        let toggle = UISwitch()
        toggle.isOn = settings.showsCrown
        toggle.onTintColor = Color.accent
        toggle.accessibilityLabel = "Crown on luckiest find"
        toggle.addAction(UIAction { [weak self, weak toggle] _ in
            guard let toggle = toggle else { return }
            self?.update { $0.showsCrown = toggle.isOn }
        }, for: .valueChanged)
        let content = UIStackView(arrangedSubviews: [icon, label, toggle])
        content.spacing = Spacing.medium
        content.alignment = .center
        row.addAutoLayoutSubviews(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: row.topAnchor, constant: Spacing.medium),
            content.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: Spacing.large),
            content.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -Spacing.large),
            content.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -Spacing.medium)
        ])
        return row
    }

    // MARK: Changes

    fileprivate func update(_ change: (inout PlaybackSettings) -> Void) {
        var updated = settings
        change(&updated)
        let sceneries = findSceneries(for: updated.game)
        if !sceneries.contains(updated.scenery) {
            updated.scenery = sceneries.first ?? .none
        }
        let area = options.encounterAreas.first { $0.id == updated.encounterArea } ?? options.encounterAreas.first
        if !(area?.techniques.contains { $0.technique == updated.technique } ?? false) {
            updated.technique = nil
        }
        guard updated != settings else { return }
        settings = updated
        rebuildSections()
    }

    @objc fileprivate func closePressed() {
        dismiss(animated: true)
    }
}
