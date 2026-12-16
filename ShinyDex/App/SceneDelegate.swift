import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

	var window: UIWindow?

	func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
		guard let windowScene = scene as? UIWindowScene else { return }
		MacWindow.configure(windowScene)
		let container = (UIApplication.shared.delegate as! AppDelegate).container
		let window = UIWindow(windowScene: windowScene)
		window.overrideUserInterfaceStyle = .dark
		window.backgroundColor = Color.Grey900
		window.tintColor = Color.Orange500
		window.rootViewController = ShinyNavigationController(rootViewController: LoadingVC(container: container))
		window.makeKeyAndVisible()
		self.window = window
	}

	func sceneDidBecomeActive(_ scene: UIScene) {
		guard let container = (UIApplication.shared.delegate as? AppDelegate)?.container else { return }
		container.runAutomaticBackup.handle(RunAutomaticBackupCommand())
		(UIApplication.shared.delegate as? AppDelegate)?.startNetworkServices()
		AchievementAnnouncer.announceNewUnlocks(using: container)
	}

	func sceneWillResignActive(_ scene: UIScene) {
		guard !ProcessInfo.processInfo.isMacCatalystApp else { return }
		(UIApplication.shared.delegate as? AppDelegate)?.stopNetworkServices()
	}

	func sceneDidEnterBackground(_ scene: UIScene) {
		(UIApplication.shared.delegate as? AppDelegate)?.container.coreDataStack.saveIfNeeded()
	}
}
