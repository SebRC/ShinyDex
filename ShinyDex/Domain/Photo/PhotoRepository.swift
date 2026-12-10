import Foundation

protocol PhotoRepository {
    func getAll() -> [Photo]
    func save(_ photo: Photo)
    func delete(id: UUID)
}
