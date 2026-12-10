import UIKit

struct PhotoSubject: Equatable {
    enum Kind: Hashable {
        case player
        case pokemon(CatchID)
    }

    let kind: Kind
    var tile: PhotoTile
}

enum PhotoArt {
    static let nativeSize = CGSize(width: 256, height: 192)
    static let aspectRatio = nativeSize.height / nativeSize.width
    fileprivate static let footDropInSpritePixels: CGFloat = 6

    static func makePlayerSheet(for game: PhotoGame, isFemale: Bool) -> OverworldSheet? {
        return OverworldSprites.makePlayerSheet(game: game == .platinum ? .Platinum : .Heartgold, isFemale: isFemale)
    }

    static func makeSheet(for pokemon: CatchSummary) -> OverworldSheet? {
        return OverworldSprites.makeCompanionSheet(number: pokemon.number, formId: pokemon.formId, gender: pokemon.gender)
    }

    static func makeSubjects(of photo: PhotoSummary) -> [PhotoSubject] {
        let player = photo.playerTile.map { [PhotoSubject(kind: .player, tile: $0)] } ?? []
        return player + photo.members.map { PhotoSubject(kind: .pokemon($0.pokemon.id), tile: $0.tile) }
    }

    static func makeSheets(of photo: PhotoSummary, isPlayerFemale: Bool) -> [PhotoSubject.Kind: OverworldSheet] {
        var sheets = [PhotoSubject.Kind: OverworldSheet]()
        sheets[.player] = makePlayerSheet(for: photo.spot.game, isFemale: isPlayerFemale)
        for member in photo.members {
            sheets[.pokemon(member.pokemon.id)] = makeSheet(for: member.pokemon)
        }
        return sheets
    }

    static func findSpotTile(_ tile: PhotoTile, on spot: PhotoSpotSummary) -> PhotoSpotTile? {
        return spot.tiles.first { $0.tile == tile }
    }

    static func makeFootPoint(of spotTile: PhotoSpotTile, in size: CGSize) -> CGPoint {
        return CGPoint(x: CGFloat(spotTile.x) * size.width, y: CGFloat(spotTile.y) * size.height)
    }

    static func makeSpriteFrame(of sheet: OverworldSheet, on spotTile: PhotoSpotTile, in size: CGSize) -> CGRect {
        let pointsPerSpritePixel = CGFloat(spotTile.scale) * size.height
        let side = sheet.frameSizeInPixels.height * pointsPerSpritePixel
        let foot = makeFootPoint(of: spotTile, in: size)
        let bottom = foot.y + footDropInSpritePixels * pointsPerSpritePixel
        return CGRect(x: foot.x - side / 2, y: bottom - side, width: side, height: side)
    }

    static func makeFootPoint(ofSpriteFrame frame: CGRect, sheet: OverworldSheet) -> CGPoint {
        let pointsPerSpritePixel = frame.height / sheet.frameSizeInPixels.height
        return CGPoint(x: frame.midX, y: frame.maxY - footDropInSpritePixels * pointsPerSpritePixel)
    }

    static func sortByDepth(_ subjects: [PhotoSubject]) -> [PhotoSubject] {
        return subjects.sorted { ($0.tile.row, $0.tile.column) < ($1.tile.row, $1.tile.column) }
    }

    static func render(spot: PhotoSpotSummary, subjects: [PhotoSubject], sheets: [PhotoSubject.Kind: OverworldSheet], scale: CGFloat) -> UIImage? {
        guard let background = UIImage(named: spot.imageName) else { return nil }
        let size = CGSize(width: nativeSize.width * scale, height: nativeSize.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.interpolationQuality = .none
            background.draw(in: CGRect(origin: .zero, size: size))
            for subject in sortByDepth(subjects) {
                guard let sheet = sheets[subject.kind], let spotTile = findSpotTile(subject.tile, on: spot),
                      let frame = sheet.makeFrameImage(ofFrame: sheet.forwardFrame) else { continue }
                frame.draw(in: makeSpriteFrame(of: sheet, on: spotTile, in: size))
            }
        }
    }
}

extension PhotoGame {
    var title: String {
        switch self {
        case .heartGoldSoulSilver: return "HeartGold and SoulSilver"
        case .platinum: return "Diamond, Pearl and Platinum"
        }
    }
}
