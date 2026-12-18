import UIKit

final class UnownChallengeVC: UIViewController {
    fileprivate static let heroSpriteSide: CGFloat = 130
    fileprivate static let maximumContentWidth: CGFloat = 640

    fileprivate let container: AppContainer
    fileprivate let challengeId: UnownChallengeID
    fileprivate var challenge: UnownChallengeDetails
    fileprivate var unownAwaitingLetter: CatchSummary?

    fileprivate let heroSprite = PokemonSpriteView()
    fileprivate let headlineLabel = UILabel(style: .title1, weight: .bold, lines: 0)
    fileprivate let explanationLabel = UILabel(style: .body, color: Color.textSecondary, lines: 0)
    fileprivate let unownStep = UnownChallengeStepView(title: "Step 1 · Shiny Unown")
    fileprivate let targetStep = UnownChallengeStepView(title: "Step 2 · The letter's Pokémon")

    init?(container: AppContainer, challengeId: UnownChallengeID) {
        guard let challenge = container.getUnownChallenge.handle(GetUnownChallengeQuery(challengeId: challengeId)) else { return nil }
        self.container = container
        self.challengeId = challengeId
        self.challenge = challenge
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Unown Challenge"
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = Color.background
        let deleteButton = UIBarButtonItem(image: UIImage(systemName: "trash"), style: .plain, target: self, action: #selector(deletePressed))
        deleteButton.accessibilityLabel = "Delete challenge"
        navigationItem.rightBarButtonItem = deleteButton
        setUpContent()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadChallenge()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let unown = unownAwaitingLetter else { return }
        unownAwaitingLetter = nil
        showLetterPicker(caption: "Which letter is this Unown?", selected: nil) { [weak self] letter in
            self?.update(.linkUnown(unown.id, letter: letter))
        }
    }

    fileprivate func setUpContent() {
        headlineLabel.textAlignment = .center
        headlineLabel.accessibilityTraits = .header
        explanationLabel.textAlignment = .center
        let hero = UIStackView(arrangedSubviews: [heroSprite, headlineLabel, explanationLabel])
        hero.axis = .vertical
        hero.spacing = Spacing.extraSmall
        let content = UIStackView(arrangedSubviews: [hero, unownStep, targetStep])
        content.axis = .vertical
        content.spacing = Spacing.extraLarge

        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        view.addAutoLayoutSubviews(scrollView)
        scrollView.pinEdges(to: view)
        scrollView.addAutoLayoutSubviews(content)
        let fillingWidth = content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -2 * Spacing.screenMargin)
        fillingWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            heroSprite.heightAnchor.constraint(equalToConstant: UnownChallengeVC.heroSpriteSide),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.large),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.extraLarge),
            content.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            content.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.contentLayoutGuide.trailingAnchor),
            content.widthAnchor.constraint(lessThanOrEqualToConstant: UnownChallengeVC.maximumContentWidth),
            fillingWidth
        ])
    }

    // MARK: Content

    fileprivate func reloadChallenge() {
        guard let updated = container.getUnownChallenge.handle(GetUnownChallengeQuery(challengeId: challengeId)) else { return }
        challenge = updated
        let heroName = challenge.isComplete ? challenge.target?.linkedCatch?.spriteAssetName : challenge.letter?.spriteAssetName
        heroSprite.setPokemon(named: heroName ?? UnownLetter.question.spriteAssetName)
        headlineLabel.text = challenge.headline
        explanationLabel.text = challenge.explanation
        unownStep.configure(makeUnownContent())
        targetStep.configure(makeTargetContent())
    }

    fileprivate func makeUnownContent() -> UnownChallengeStepView.Content {
        guard let letter = challenge.letter else {
            return UnownChallengeStepView.Content(
                image: UnownLetter.question.image, title: "Unown", subtitle: makeEncountersText(for: challenge.unown),
                buttons: makeHuntButtons(for: challenge.unown) + [
                    UnownChallengeStepView.Button(title: "Set the letter only", style: .secondary) { [weak self] in self?.chooseLetter() }
                ])
        }
        let caught = challenge.unown.linkedCatch
        let reset = UIAction(title: caught == nil ? "Clear letter" : "Unlink catch", attributes: .destructive) { [weak self] _ in self?.update(.resetUnown) }
        let change = UIAction(title: "Change letter") { [weak self] _ in self?.chooseLetter() }
        let link = UIAction(title: caught == nil ? "Link a catch" : "Link a different catch") { [weak self] _ in self?.linkCatch(for: .unown) }
        let canLink = challenge.unown.linkableCatchCount > (caught == nil ? 0 : 1)
        return UnownChallengeStepView.Content(
            image: letter.image, title: letter.title, subtitle: caught.map(makeCatchText) ?? "No catch linked", isDone: true,
            menu: UIMenu(children: [change] + (canLink ? [link] : []) + [reset]),
            onTap: caught.map { caught in { [weak self] in self?.showCatch(caught) } })
    }

    fileprivate func makeTargetContent() -> UnownChallengeStepView.Content {
        guard let letter = challenge.letter else {
            return UnownChallengeStepView.Content(image: nil, title: "Waiting for a letter", subtitle: "Unlocks when you have your shiny Unown", isLocked: true)
        }
        guard let target = challenge.target else {
            return UnownChallengeStepView.Content(
                image: nil, title: letter.candidatesTitle, subtitle: "\(findCandidates(for: letter).count.grouped) Pokémon to choose from",
                buttons: [UnownChallengeStepView.Button(title: "Choose a Pokémon", style: .primary) { [weak self] in self?.chooseTarget() }])
        }
        let chooseAnother = UIAction(title: "Choose another Pokémon") { [weak self] _ in self?.chooseTarget() }
        guard let caught = target.linkedCatch else {
            return UnownChallengeStepView.Content(
                image: PokemonSprites.makeImage(pokemonName: target.pokemonName), title: target.pokemonName, subtitle: makeEncountersText(for: target),
                buttons: makeHuntButtons(for: target), menu: UIMenu(children: [chooseAnother]))
        }
        let link = UIAction(title: "Link a different catch") { [weak self] _ in self?.linkCatch(for: .target) }
        let unlink = UIAction(title: "Unlink catch", attributes: .destructive) { [weak self] _ in self?.update(.linkTarget(nil)) }
        return UnownChallengeStepView.Content(
            image: caught.spriteImage, title: caught.speciesTitle, subtitle: makeCatchText(for: caught), isDone: true,
            menu: UIMenu(children: (target.linkableCatchCount > 1 ? [link] : []) + [chooseAnother, unlink]),
            onTap: { [weak self] in self?.showCatch(caught) })
    }

    fileprivate func makeHuntButtons(for hunt: UnownChallengeDetails.Hunt) -> [UnownChallengeStepView.Button] {
        let step: UnownChallengeStep = hunt == challenge.unown ? .unown : .target
        let track = hunt.isBeingHunted
            ? UnownChallengeStepView.Button(title: "Open tracker", style: .primary) { [weak self] in self?.showTracker(for: hunt) }
            : UnownChallengeStepView.Button(title: "Start hunting", style: .primary) { [weak self] in self?.startHunt(for: hunt) }
        let link = UnownChallengeStepView.Button(title: "Link a catch", style: .tinted) { [weak self] in self?.linkCatch(for: step) }
        return [track, link]
    }

    fileprivate func makeEncountersText(for hunt: UnownChallengeDetails.Hunt) -> String {
        guard hunt.encounters > 0 || hunt.isBeingHunted else { return "Not hunting yet" }
        return hunt.encounters.formattedEncounters
    }

    fileprivate func makeCatchText(for caught: CatchSummary) -> String {
        return [caught.encounters.formattedEncounters, caught.game.displayName, caught.formattedCaughtDate].compactMap { $0 }.joined(separator: " · ")
    }

    fileprivate func findCandidates(for letter: UnownLetter) -> [UnownTargetCandidate] {
        return container.getUnownTargetCandidates.handle(GetUnownTargetCandidatesQuery(letter: letter))
    }

    // MARK: Actions

    fileprivate func update(_ change: UpdateUnownChallengeCommand.Change) {
        do {
            try container.updateUnownChallenge.handle(UpdateUnownChallengeCommand(challengeId: challengeId, change: change))
            Haptics.playSuccess()
        }
        catch {
            let alert = UIAlertController(title: "Couldn't update the challenge", message: "The catch could not be saved. Try again.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            alert.view.tintColor = Color.accent
            present(alert, animated: true)
        }
        reloadChallenge()
    }

    fileprivate func startHunt(for hunt: UnownChallengeDetails.Hunt) {
        container.startUnownChallengeHunt.handle(StartUnownChallengeHuntCommand(number: hunt.number))
        Haptics.playSuccess()
        showTracker(for: hunt)
    }

    fileprivate func showTracker(for hunt: UnownChallengeDetails.Hunt) {
        guard let tracker = ShinyTrackerVC(container: container, number: hunt.number) else { return }
        navigationController?.pushViewController(tracker, animated: true)
    }

    fileprivate func showCatch(_ caught: CatchSummary) {
        guard let detail = CatchDetailTVC(container: container, catchId: caught.id) else { return }
        navigationController?.pushViewController(detail, animated: true)
    }

    fileprivate func linkCatch(for step: UnownChallengeStep) {
        guard let hunt = step == .unown ? challenge.unown : challenge.target else { return }
        let catches = container.getLinkableUnownChallengeCatches.handle(GetLinkableUnownChallengeCatchesQuery(challengeId: challengeId, step: step))
        let usedOnce = "Each catch can be used in one challenge."
        let target = LinkCatchTarget(number: hunt.number, pokemonName: hunt.pokemonName, linkedCatchId: hunt.linkedCatch?.id, collectionName: "Unown challenge",
                                     linkingRule: step == .unown ? usedOnce : "Includes shinies that evolved from \(hunt.pokemonName). \(usedOnce)",
                                     nothingToLinkMessage: "Log a shiny \(hunt.pokemonName) from its tracker, then link it here. Catches used in another challenge can't be linked again.")
        let picker = LinkCatchTVC(target: target, catches: catches) { [weak self] caught in
            switch step {
            case .unown: self?.linkUnown(caught)
            case .target: self?.update(.linkTarget(caught.id))
            }
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func linkUnown(_ caught: CatchSummary) {
        guard let formId = caught.formId, let letter = UnownLetter(formId: formId) else {
            unownAwaitingLetter = caught
            return
        }
        update(.linkUnown(caught.id, letter: letter))
    }

    fileprivate func chooseLetter() {
        showLetterPicker(caption: "Your shiny Unown", selected: challenge.letter) { [weak self] letter in
            self?.update(.setLetter(letter))
        }
    }

    fileprivate func showLetterPicker(caption: String, selected: UnownLetter?, onPick: @escaping (UnownLetter) -> Void) {
        let items = UnownLetter.all.map { IconGridItem(title: $0.symbol, image: $0.image, accessibilityLabel: $0.title) }
        let picker = GridPickerVC(title: "Letter", caption: caption, items: items, currentIndex: selected.flatMap { UnownLetter.all.firstIndex(of: $0) }) { index in
            onPick(UnownLetter.all[index])
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    fileprivate func chooseTarget() {
        guard let letter = challenge.letter else { return }
        let picker = UnownTargetPickerTVC(letter: letter, candidates: findCandidates(for: letter), selectedNumber: challenge.target?.number) { [weak self] number in
            self?.update(.chooseTarget(number: number))
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    @objc fileprivate func deletePressed() {
        presentDeleteUnownChallengeConfirmation { [weak self] in
            guard let self = self else { return }
            self.container.deleteUnownChallenge.handle(DeleteUnownChallengeCommand(challengeId: self.challengeId))
            self.navigationController?.popViewController(animated: true)
        }
    }
}
