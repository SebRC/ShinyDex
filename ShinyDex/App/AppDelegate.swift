import UIKit

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate
{
    let saveSyncLinkServer = SaveSyncLinkServer()
    let nearbyDeviceFinder = BonjourNearbyDeviceFinder()
    lazy var container = AppContainer.makeLive(linkServer: saveSyncLinkServer, nearbyDeviceFinder: nearbyDeviceFinder)
    lazy var saveSyncLink = SaveSyncLinkCoordinator(container: container, server: saveSyncLinkServer)
    lazy var deviceCopyServer = DeviceCopyServer { [unowned self] in
        try? self.container.exportBackup.handle(ExportBackupQuery()).data
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        return true
    }

    func startNetworkServices() {
        saveSyncLink.becomeActive()
        deviceCopyServer.start()
    }

    func stopNetworkServices() {
        saveSyncLink.resignActive()
        deviceCopyServer.stop()
    }

    override func buildMenu(with builder: UIMenuBuilder) {
        super.buildMenu(with: builder)
        guard builder.system == .main else { return }
        builder.remove(menu: .format)
        builder.remove(menu: .toolbar)
        builder.remove(menu: .help)
        builder.insertSibling(HuntMenu.make(), afterMenu: .view)
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
    }
}
