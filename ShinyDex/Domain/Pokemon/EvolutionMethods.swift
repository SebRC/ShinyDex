import Foundation

struct EvolutionItem: Equatable {
    let id: String
    let name: String
}

struct EvolutionMethod: Equatable {
    enum Kind: String {
        case level
        case item
        case heldItem
        case friendship
        case trade
        case other
    }

    let kind: Kind
    var level: Int? = nil
    var item: EvolutionItem? = nil
    var timeOfDay: String? = nil
    var detail: String? = nil
}

struct EvolutionMethods {
    fileprivate let methodsByNumber: [Int: EvolutionMethod]

    init(methodsByNumber: [Int: EvolutionMethod] = [:]) {
        self.methodsByNumber = methodsByNumber
    }

    func findMethod(evolvingInto number: Int) -> EvolutionMethod? {
        return methodsByNumber[number]
    }
}
