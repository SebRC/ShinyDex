import Foundation

struct CatchProfile: Equatable {
    var catchRate: Int
    let types: [String]
    let weightInHectograms: Int
    var isInMoonStoneLine = false

    var weightInKilograms: Double {
        return Double(weightInHectograms) / 10
    }
}

struct SpeciesCatchProfiles: Equatable {
    let standard: CatchProfile
    let profilesByFormId: [String: CatchProfile]
    var catchRatesByGame = [Games: Int]()
}

struct PokemonCatchData {
    private let profilesByNumber: [Int: SpeciesCatchProfiles]

    init(profilesByNumber: [Int: SpeciesCatchProfiles] = [:]) {
        self.profilesByNumber = profilesByNumber
    }

    func findProfile(of number: Int, formId: String?) -> CatchProfile? {
        guard let species = profilesByNumber[number] else { return nil }
        return formId.flatMap { species.profilesByFormId[$0] } ?? species.standard
    }

    func findProfile(of number: Int, formId: String?, in game: Games) -> CatchProfile? {
        guard var profile = findProfile(of: number, formId: formId) else { return nil }
        profile.catchRate = profilesByNumber[number]?.catchRatesByGame[game] ?? profile.catchRate
        return profile
    }
}
