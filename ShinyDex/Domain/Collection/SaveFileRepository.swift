import Foundation

protocol SaveFileRepository {
    func getAll() -> [SaveFile]
    func save(_ saveFile: SaveFile)
    func delete(id: UUID)
}

protocol CatchPlacementRepository {
    func getAll() -> [CatchPlacement]
    func save(_ placement: CatchPlacement)
    func delete(id: UUID)
}
