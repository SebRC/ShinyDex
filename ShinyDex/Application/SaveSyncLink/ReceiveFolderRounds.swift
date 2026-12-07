import Foundation

struct ReceiveFolderRoundsCommand {}

final class ReceiveFolderRoundsHandler {
    private let linkFolder: SaveSyncLinkFolder
    private let applyHuntRounds: ApplyHuntRoundsHandler

    init(linkFolder: SaveSyncLinkFolder, applyHuntRounds: ApplyHuntRoundsHandler) {
        self.linkFolder = linkFolder
        self.applyHuntRounds = applyHuntRounds
    }

    @discardableResult
    func handle(_ command: ReceiveFolderRoundsCommand) -> AppliedHuntRounds {
        guard linkFolder.isAvailable, let fileNames = try? linkFolder.listFileNames() else { return .none }
        return fileNames
            .filter(SaveSyncLink.isRoundsFileName)
            .sorted()
            .reduce(AppliedHuntRounds.none) { applied, fileName in
                applied.merging(receiveRounds(inFileNamed: fileName))
            }
    }

    private func receiveRounds(inFileNamed fileName: String) -> AppliedHuntRounds {
        guard let data = try? linkFolder.readFile(named: fileName),
              let file = try? LinkCoding.makeDecoder().decode(LinkRoundsFile.self, from: data) else { return .none }
        let applied = applyHuntRounds.handle(ApplyHuntRoundsCommand(events: file.events))
        try? linkFolder.deleteFile(named: fileName)
        return applied
    }
}
