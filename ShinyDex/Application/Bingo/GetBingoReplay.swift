import Foundation

struct GetBingoReplayQuery {
    let boardId: BingoBoardID
}

struct BingoReplay: Equatable {
    struct Square: Equatable {
        let index: Int
        let pokemonName: String?
        let formId: String?
    }

    struct Find: Equatable {
        let index: Int
        let caught: CatchSummary
        let completedLines: [[Int]]
        let completesBoard: Bool
    }

    let boardName: String
    let size: BingoBoardSize
    let squares: [Square]
    let finds: [Find]

    var completedLineCount: Int {
        return finds.reduce(0) { $0 + $1.completedLines.count }
    }
}

final class GetBingoReplayHandler {
    private let forms: PokemonForms
    private let bingoBoardRepository: BingoBoardRepository
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let evolutions: Evolutions

    init(bingoBoardRepository: BingoBoardRepository, catchRepository: CatchRepository, pokemonRepository: PokemonRepository, evolutions: Evolutions, forms: PokemonForms = PokemonForms()) {
        self.forms = forms
        self.bingoBoardRepository = bingoBoardRepository
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.evolutions = evolutions
    }

    func handle(_ query: GetBingoReplayQuery) -> BingoReplay? {
        guard let board = bingoBoardRepository.find(query.boardId) else { return nil }
        let allPokemon = pokemonRepository.getAll()
        let mapper = CatchSummaryMapper(allPokemon: allPokemon, forms: forms)
        let links = BingoCatchLinks(catches: catchRepository.getAll(), evolutions: evolutions)
        let squares = board.cells.enumerated().map { index, cell in
            BingoReplay.Square(index: index, pokemonName: cell.number.flatMap { allPokemon[safe: $0]?.name }, formId: cell.formId)
        }
        let linked = board.cells.indices.compactMap { index -> (index: Int, caught: CatchSummary)? in
            guard let caught = board.findLinkedCatch(at: index, in: links.catchesById), let summary = mapper.makeSummary(of: caught) else { return nil }
            return (index, summary)
        }
        let ordered = linked.sorted { ($0.caught.caughtDate ?? .distantFuture, $0.index) < ($1.caught.caughtDate ?? .distantFuture, $1.index) }
        let lines = board.findLines()
        var obtained = Set<Int>()
        let finds = ordered.map { found -> BingoReplay.Find in
            obtained.insert(found.index)
            let completed = lines.filter { $0.contains(found.index) && $0.allSatisfy(obtained.contains) }
            return BingoReplay.Find(index: found.index, caught: found.caught, completedLines: completed, completesBoard: obtained.count == board.cells.count)
        }
        return BingoReplay(boardName: board.name, size: board.size, squares: squares, finds: finds)
    }
}
