import Foundation

struct PhotoTile: Hashable {
    let column: Int
    let row: Int

    func findDistance(to other: PhotoTile) -> Int {
        return abs(column - other.column) + abs(row - other.row)
    }
}

struct PhotoSpotTile: Equatable {
    let tile: PhotoTile
    let x: Double
    let y: Double
    let scale: Double
    let defaultSlot: Int?
}

enum PhotoGame: String {
    case heartGoldSoulSilver
    case platinum

    var games: Set<Games> {
        switch self {
        case .heartGoldSoulSilver: return [.Heartgold, .SoulSilver]
        case .platinum: return [.Diamond, .Pearl, .Platinum]
        }
    }
}

struct PhotoSpot: Equatable {
    static let playerTile = PhotoTile(column: 0, row: 0)

    let id: Int
    let name: String
    let region: String
    let game: PhotoGame
    let imageName: String
    let tiles: [PhotoSpotTile]

    func contains(_ tile: PhotoTile) -> Bool {
        return tiles.contains { $0.tile == tile }
    }

    func findDefaultPlayerTile() -> PhotoTile? {
        return contains(PhotoSpot.playerTile) ? PhotoSpot.playerTile : findFreeTiles(count: 1, avoiding: []).first
    }

    func findFreeTiles(count: Int, avoiding taken: Set<PhotoTile>) -> [PhotoTile] {
        let slotted = tiles.filter { $0.defaultSlot != nil }.sorted { $0.defaultSlot! < $1.defaultSlot! }.map { $0.tile }
        let nearest = tiles.map { $0.tile }.sorted {
            ($0.findDistance(to: PhotoSpot.playerTile), $0.row, $0.column) < ($1.findDistance(to: PhotoSpot.playerTile), $1.row, $1.column)
        }
        var free = [PhotoTile]()
        for tile in slotted + nearest where free.count < count && !taken.contains(tile) && !free.contains(tile) {
            free.append(tile)
        }
        return free
    }
}

struct PhotoSpotCatalog {
    let spots: [PhotoSpot]

    func findSpot(id: Int) -> PhotoSpot? {
        return spots.first { $0.id == id }
    }
}
