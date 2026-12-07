import Foundation

struct HuntRoundEvent: Codable, Equatable {
    let id: UUID
    let huntId: UUID
    let rounds: Int
    let date: Date
    let trigger: String
}

struct LinkHuntPokemon: Codable, Equatable {
    let number: Int
    let name: String
    let encounters: Int
    let increment: Int
    let shinyOdds: Int
}

struct LinkHunt: Codable, Equatable {
    let id: UUID
    let name: String
    let pokemon: [LinkHuntPokemon]
}

struct LinkHuntsSnapshot: Codable, Equatable {
    let hunts: [LinkHunt]
    let appliedIds: [UUID]
}
