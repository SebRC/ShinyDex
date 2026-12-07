import Foundation

protocol SaveSyncLinkFolder {
    var isAvailable: Bool { get }
    func listFileNames() throws -> [String]
    func readFile(named fileName: String) throws -> Data
    func deleteFile(named fileName: String) throws
    func write(_ data: Data, toFileNamed fileName: String) throws
}
