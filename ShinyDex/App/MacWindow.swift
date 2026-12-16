import UIKit

enum MacWindow {
    static let minimumSize = CGSize(width: 390, height: 700)
    static let maximumSize = CGSize(width: 640, height: 1600)

    static func configure(_ windowScene: UIWindowScene) {
        guard ProcessInfo.processInfo.isMacCatalystApp else { return }
        windowScene.sizeRestrictions?.minimumSize = minimumSize
        windowScene.sizeRestrictions?.maximumSize = maximumSize
        #if targetEnvironment(macCatalyst)
        windowScene.titlebar?.titleVisibility = .hidden
        windowScene.titlebar?.toolbar = nil
        #endif
    }
}
