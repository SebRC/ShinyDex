import Foundation

enum PhotoSpotsLoader {
    private struct File: Decodable {
        let spots: [Spot]
    }

    private struct Spot: Decodable {
        let id: Int
        let name: String
        let region: String
        let game: String
        let image: String
        let tiles: [Tile]
    }

    private struct Tile: Decodable {
        let column: Int
        let row: Int
        let x: Double
        let y: Double
        let scale: Double
        let defaultSlot: Int?
    }

    static func load(from resourceLoader: ResourceLoader) -> PhotoSpotCatalog {
        guard let data = resourceLoader.loadData(ofResource: "photoSpots", withExtension: "json"),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            return PhotoSpotCatalog(spots: [])
        }
        return PhotoSpotCatalog(spots: file.spots.compactMap { spot in
            guard let game = PhotoGame(rawValue: spot.game) else { return nil }
            return PhotoSpot(id: spot.id, name: spot.name, region: spot.region, game: game, imageName: spot.image, tiles: spot.tiles.map {
                PhotoSpotTile(tile: PhotoTile(column: $0.column, row: $0.row), x: $0.x, y: $0.y, scale: $0.scale, defaultSlot: $0.defaultSlot)
            })
        })
    }
}
