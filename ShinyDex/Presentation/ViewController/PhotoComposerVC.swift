import UIKit

final class PhotoComposerVC: UIViewController {
    fileprivate enum Mode {
        case taking
        case rearranging(PhotoID)
    }

    fileprivate let container: AppContainer
    fileprivate let spot: PhotoSpotSummary
    fileprivate let isPlayerFemale: Bool
    fileprivate let mode: Mode
    fileprivate let canvas = PhotoCanvasView()
    fileprivate let playerSwitch = UISwitch()
    fileprivate let partyButton = UIButton.make(.secondary, title: "Choose Party", symbolName: "person.3")
    fileprivate var candidates = PhotoCandidates(game: .heartGoldSoulSilver, caughtInGame: [], caughtElsewhere: [])
    fileprivate var pokemonById = [CatchID: CatchSummary]()
    fileprivate var subjects = [PhotoSubject]()

    init(container: AppContainer, spot: PhotoSpotSummary, isPlayerFemale: Bool) {
        self.container = container
        self.spot = spot
        self.isPlayerFemale = isPlayerFemale
        mode = .taking
        super.init(nibName: nil, bundle: nil)
    }

    init(container: AppContainer, photo: PhotoSummary, isPlayerFemale: Bool) {
        self.container = container
        spot = photo.spot
        self.isPlayerFemale = isPlayerFemale
        mode = .rearranging(photo.id)
        super.init(nibName: nil, bundle: nil)
        subjects = PhotoArt.makeSubjects(of: photo)
        photo.members.forEach { pokemonById[$0.pokemon.id] = $0.pokemon }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = spot.name
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = Color.background
        let saveButton = UIBarButtonItem(image: UIImage(systemName: "checkmark"), style: .plain, target: self, action: #selector(savePressed))
        saveButton.accessibilityLabel = "Save photo"
        navigationItem.rightBarButtonItem = saveButton

        candidates = container.getPhotoCandidates.handle(GetPhotoCandidatesQuery(game: spot.game))
        candidates.all.forEach { pokemonById[$0.id] = $0 }
        if case .taking = mode {
            let party = Array(candidates.all.prefix(Photo.maximumMembers))
            subjects = spot.defaultPlayerTile.map { [PhotoSubject(kind: .player, tile: $0)] } ?? []
            changeParty(to: party.map { $0.id })
        }

        let hintLabel = UILabel(style: .footnote, color: Color.textSecondary)
        hintLabel.text = "Drag anyone to move them. Pokémon can only stand where you can walk."
        hintLabel.numberOfLines = 0
        let playerLabel = UILabel(style: .body, color: Color.textPrimary)
        playerLabel.text = "Include yourself"
        playerSwitch.onTintColor = Color.accent
        playerSwitch.isOn = subjects.contains { $0.kind == .player }
        playerSwitch.isEnabled = spot.defaultPlayerTile != nil
        playerSwitch.addTarget(self, action: #selector(playerSwitchChanged), for: .valueChanged)
        let playerRow = UIStackView(arrangedSubviews: [playerLabel, playerSwitch])
        playerRow.alignment = .center
        partyButton.addTarget(self, action: #selector(partyPressed), for: .touchUpInside)
        canvas.onArrange = { [weak self] arranged in self?.subjects = arranged }

        let stack = UIStackView(arrangedSubviews: [canvas, hintLabel, partyButton, playerRow])
        stack.axis = .vertical
        stack.spacing = Spacing.large
        stack.setCustomSpacing(Spacing.small, after: canvas)
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        view.addAutoLayoutSubviews(scrollView)
        scrollView.addAutoLayoutSubviews(stack)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.large),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.large),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: Spacing.screenMargin),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -Spacing.screenMargin),
            canvas.heightAnchor.constraint(equalTo: canvas.widthAnchor, multiplier: PhotoArt.aspectRatio)
        ])
        updateCanvas()
    }

    fileprivate var partyIds: [CatchID] {
        return subjects.compactMap { subject in
            if case .pokemon(let id) = subject.kind {
                return id
            }
            return nil
        }
    }

    fileprivate func changeParty(to ids: [CatchID]) {
        subjects = subjects.filter { subject in
            if case .pokemon(let id) = subject.kind {
                return ids.contains(id)
            }
            return true
        }
        let newIds = ids.filter { !partyIds.contains($0) }
        let freeTiles = spot.findFreeTiles(count: newIds.count, avoiding: Set(subjects.map { $0.tile }))
        subjects += zip(newIds, freeTiles).map { PhotoSubject(kind: .pokemon($0.0), tile: $0.1) }
    }

    fileprivate func updateCanvas() {
        var sheets = [PhotoSubject.Kind: OverworldSheet]()
        sheets[.player] = PhotoArt.makePlayerSheet(for: spot.game, isFemale: isPlayerFemale)
        for id in partyIds {
            sheets[.pokemon(id)] = pokemonById[id].flatMap(PhotoArt.makeSheet)
        }
        canvas.configure(spot: spot, subjects: subjects, sheets: sheets)
        partyButton.setTitle(partyIds.isEmpty ? "Choose Party" : "Party · \(partyIds.count) of \(Photo.maximumMembers)", for: .normal)
    }

    @objc fileprivate func playerSwitchChanged() {
        subjects.removeAll { $0.kind == .player }
        if playerSwitch.isOn, let tile = spot.defaultPlayerTile.flatMap({ tile in subjects.contains { $0.tile == tile } ? nil : tile })
            ?? spot.findFreeTiles(count: 1, avoiding: Set(subjects.map { $0.tile })).first {
            subjects.insert(PhotoSubject(kind: .player, tile: tile), at: 0)
        }
        updateCanvas()
    }

    @objc fileprivate func partyPressed() {
        let picker = PhotoPartyPickerTVC(candidates: candidates, selectedIds: partyIds) { [weak self] ids in
            self?.changeParty(to: ids)
            self?.updateCanvas()
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    @objc fileprivate func savePressed() {
        let playerTile = subjects.first { $0.kind == .player }?.tile
        let placements = subjects.compactMap { subject -> PhotoPlacement? in
            if case .pokemon(let id) = subject.kind {
                return PhotoPlacement(catchId: id, tile: subject.tile)
            }
            return nil
        }
        switch mode {
        case .taking:
            container.takePhoto.handle(TakePhotoCommand(spotId: spot.id, playerTile: playerTile, placements: placements))
            Haptics.playSuccess()
            if let album = navigationController?.viewControllers.first(where: { $0 is PhotoAlbumTVC }) {
                navigationController?.popToViewController(album, animated: true)
            }
            else {
                navigationController?.popViewController(animated: true)
            }
        case .rearranging(let id):
            container.rearrangePhoto.handle(RearrangePhotoCommand(photoId: id, playerTile: playerTile, placements: placements))
            Haptics.playSuccess()
            navigationController?.popViewController(animated: true)
        }
    }
}
