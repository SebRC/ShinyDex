import UIKit

final class EvolutionVC: UIViewController {
    fileprivate let scene: EvolutionSceneView
    fileprivate let onClose: () -> Void
    fileprivate var hasAppeared = false

    init(oldName: String, oldFormId: String?, newName: String, onClose: @escaping () -> Void) {
        scene = EvolutionSceneView(oldName: oldName, newName: newName, oldAssetName: PokemonSprites.makeAssetName(pokemonName: oldName, formId: oldFormId),
                                   newAssetName: PokemonSprites.makeAssetName(pokemonName: newName, formId: nil),
                                   oldSprite: PokemonSprites.makeLargeImage(pokemonName: oldName, formId: oldFormId),
                                   newSprite: PokemonSprites.makeLargeImage(pokemonName: newName))
        self.onClose = onClose
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Color.background
        view.addAutoLayoutSubviews(scene)
        scene.pinEdges(to: view)
        scene.onEvolved = {
            Haptics.playSuccess()
        }
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(scenePressed)))
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasAppeared else { return }
        hasAppeared = true
        if UIAccessibility.isReduceMotionEnabled {
            scene.skipToEnd()
        } else {
            scene.play()
        }
    }

    @objc fileprivate func scenePressed() {
        guard scene.isFinished else {
            scene.skipToEnd()
            return
        }
        dismiss(animated: true, completion: onClose)
    }
}
