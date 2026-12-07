import Foundation

struct PublishLinkHuntsCommand {
    let snapshot: LinkHuntsSnapshot
}

final class PublishLinkHuntsHandler {
    private let linkFolder: SaveSyncLinkFolder

    init(linkFolder: SaveSyncLinkFolder) {
        self.linkFolder = linkFolder
    }

    @discardableResult
    func handle(_ command: PublishLinkHuntsCommand) -> Bool {
        guard linkFolder.isAvailable, let data = try? LinkCoding.makeEncoder().encode(command.snapshot) else { return false }
        do {
            try linkFolder.write(data, toFileNamed: SaveSyncLink.huntsFileName)
            return true
        }
        catch {
            return false
        }
    }
}
