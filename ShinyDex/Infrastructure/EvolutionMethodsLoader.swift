import Foundation

enum EvolutionMethodsLoader {
    private struct File: Decodable {
        let methods: [String: Method]
    }

    private struct Method: Decodable {
        let kind: String
        let level: Int?
        let item: Item?
        let time: String?
        let detail: String?
    }

    private struct Item: Decodable {
        let id: String
        let name: String
    }

    static func load(from resourceLoader: ResourceLoader) -> EvolutionMethods {
        guard let data = resourceLoader.loadData(ofResource: "evolutionMethods", withExtension: "json"),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            return EvolutionMethods()
        }
        var methods = [Int: EvolutionMethod]()
        for (key, method) in file.methods {
            guard let number = Int(key), let kind = EvolutionMethod.Kind(rawValue: method.kind) else { continue }
            methods[number] = EvolutionMethod(kind: kind, level: method.level, item: method.item.map { EvolutionItem(id: $0.id, name: $0.name) },
                                              timeOfDay: method.time, detail: method.detail)
        }
        return EvolutionMethods(methodsByNumber: methods)
    }
}
