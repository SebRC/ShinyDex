import Foundation

final class BookmarkedSaveSyncLinkFolder: SaveSyncLinkFolder {
    private static let iCloudPlaceholderPrefix = "."
    private static let iCloudPlaceholderSuffix = ".icloud"

    private let backupFolder: BookmarkedBackupFolder

    init(backupFolder: BookmarkedBackupFolder) {
        self.backupFolder = backupFolder
    }

    var isAvailable: Bool {
        return backupFolder.name != nil
    }

    func listFileNames() throws -> [String] {
        return try accessLinkFolder { linkFolder in
            guard FileManager.default.fileExists(atPath: linkFolder.path) else { return [] }
            let names = try FileManager.default.contentsOfDirectory(atPath: linkFolder.path)
            names.compactMap(BookmarkedSaveSyncLinkFolder.findDownloadableName).forEach { name in
                try? FileManager.default.startDownloadingUbiquitousItem(at: linkFolder.appendingPathComponent(name))
            }
            return names.filter { BookmarkedSaveSyncLinkFolder.findDownloadableName(in: $0) == nil }
        }
    }

    func readFile(named fileName: String) throws -> Data {
        return try accessLinkFolder { linkFolder in
            var coordinationError: NSError?
            var result: Result<Data, Error> = .failure(BackupFolderError.unreachable)
            NSFileCoordinator().coordinate(readingItemAt: linkFolder.appendingPathComponent(fileName), options: [], error: &coordinationError) { url in
                result = Result { try Data(contentsOf: url) }
            }
            if let coordinationError = coordinationError {
                throw coordinationError
            }
            return try result.get()
        }
    }

    func deleteFile(named fileName: String) throws {
        try accessLinkFolder { linkFolder in
            try backupFolder.coordinate(linkFolder.appendingPathComponent(fileName), options: .forDeleting) { target in
                try FileManager.default.removeItem(at: target)
            }
        }
    }

    func write(_ data: Data, toFileNamed fileName: String) throws {
        try accessLinkFolder { linkFolder in
            try FileManager.default.createDirectory(at: linkFolder, withIntermediateDirectories: true)
            try backupFolder.coordinate(linkFolder.appendingPathComponent(fileName), options: .forReplacing) { destination in
                try data.write(to: destination, options: .atomic)
            }
        }
    }

    private func accessLinkFolder<Result>(_ body: (URL) throws -> Result) throws -> Result {
        return try backupFolder.accessFolder { folder in
            try body(folder.appendingPathComponent(SaveSyncLink.folderName, isDirectory: true))
        }
    }

    private static func findDownloadableName(in placeholderName: String) -> String? {
        guard placeholderName.hasPrefix(iCloudPlaceholderPrefix), placeholderName.hasSuffix(iCloudPlaceholderSuffix) else { return nil }
        return String(placeholderName.dropFirst(iCloudPlaceholderPrefix.count).dropLast(iCloudPlaceholderSuffix.count))
    }
}
