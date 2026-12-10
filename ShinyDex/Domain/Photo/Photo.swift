import Foundation

struct PhotoMember: Equatable {
    let catchId: UUID
    let tile: PhotoTile
}

struct Photo: Equatable {
    static let maximumMembers = 6
    static let highestPhotographableNumber = 492

    let id: UUID
    let spotId: Int
    let takenDate: Date
    var playerTile: PhotoTile?
    var members: [PhotoMember]

    init(id: UUID = UUID(), spotId: Int, takenDate: Date, playerTile: PhotoTile?, members: [PhotoMember]) {
        self.id = id
        self.spotId = spotId
        self.takenDate = takenDate
        self.playerTile = playerTile
        self.members = Photo.normalizeMembers(members, playerTile: playerTile)
    }

    static func canPhotograph(number: Int) -> Bool {
        return (0...highestPhotographableNumber).contains(number)
    }

    static func normalizeMembers(_ members: [PhotoMember], playerTile: PhotoTile?) -> [PhotoMember] {
        var takenTiles = Set(playerTile.map { [$0] } ?? [])
        var catchIds = Set<UUID>()
        var normalized = [PhotoMember]()
        for member in members where !takenTiles.contains(member.tile) && !catchIds.contains(member.catchId) {
            takenTiles.insert(member.tile)
            catchIds.insert(member.catchId)
            normalized.append(member)
        }
        return Array(normalized.prefix(maximumMembers))
    }

    func placing(on spot: PhotoSpot) -> Photo {
        let player = playerTile.flatMap { spot.contains($0) ? $0 : nil }
        return Photo(id: id, spotId: spotId, takenDate: takenDate, playerTile: player, members: members.filter { spot.contains($0.tile) })
    }
}
