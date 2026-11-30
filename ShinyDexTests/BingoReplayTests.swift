import XCTest
@testable import ShinyDex

final class BingoReplayTests: XCTestCase {
    private var pokemon: InMemoryPokemonRepository!
    private var catches: InMemoryCatchRepository!
    private var boards: InMemoryBingoBoardRepository!
    private let evolutions = Evolutions(evolvesFrom: [-1, 0, 1, -1])
    private let firstDay = Date(timeIntervalSince1970: 1_600_000_000)

    override func setUp() {
        pokemon = InMemoryPokemonRepository(names: ["Bulbasaur", "Ivysaur", "Venusaur", "Charmander"])
        catches = InMemoryCatchRepository()
        boards = InMemoryBingoBoardRepository()
    }

    private func createBoard() -> BingoBoardID {
        return CreateBingoBoardHandler(bingoBoardRepository: boards).handle(CreateBingoBoardCommand(name: "Kanto", size: .three, pokemonNumbers: Array(repeating: 3, count: 9)))
    }

    private func link(_ index: Int, onDay day: Int?, on id: BingoBoardID) {
        let caught = Catch(pokemon: pokemon.get(number: 3)!, caughtBall: "poke", caughtDate: day.map { firstDay.addingTimeInterval(Double($0) * 86_400) })
        catches.insert(caught)
        catches.save()
        UpdateBingoBoardHandler(bingoBoardRepository: boards).handle(UpdateBingoBoardCommand(boardId: id, change: .link(at: index, catchId: CatchID(rawValue: caught.id))))
    }

    private func getReplay(_ id: BingoBoardID) throws -> BingoReplay {
        return try XCTUnwrap(GetBingoReplayHandler(bingoBoardRepository: boards, catchRepository: catches, pokemonRepository: pokemon, evolutions: evolutions)
            .handle(GetBingoReplayQuery(boardId: id)))
    }

    func test_finds_followTheOrderTheShiniesWereCaught_withUndatedOnesLast() throws {
        let id = createBoard()
        link(4, onDay: 3, on: id)
        link(0, onDay: nil, on: id)
        link(8, onDay: 1, on: id)

        let replay = try getReplay(id)

        XCTAssertEqual(replay.boardName, "Kanto")
        XCTAssertEqual(replay.squares.count, 9)
        XCTAssertEqual(replay.finds.map { $0.index }, [8, 4, 0])
        XCTAssertEqual(replay.finds.first?.caught.pokemonName, "Charmander")
    }

    func test_aLine_isCelebratedOnTheFindThatCompletesIt() throws {
        let id = createBoard()
        link(0, onDay: 1, on: id)
        link(2, onDay: 2, on: id)
        link(1, onDay: 3, on: id)

        let replay = try getReplay(id)

        XCTAssertEqual(replay.finds.map { $0.completedLines }, [[], [], [[0, 1, 2]]])
        XCTAssertEqual(replay.completedLineCount, 1)
        XCTAssertFalse(replay.finds.contains { $0.completesBoard })
    }

    func test_theLastSquare_completesTheBoardAndEveryLineThroughIt() throws {
        let id = createBoard()
        for (day, index) in [0, 1, 2, 3, 5, 6, 7, 8, 4].enumerated() {
            link(index, onDay: day, on: id)
        }

        let replay = try getReplay(id)

        XCTAssertEqual(replay.finds.last?.index, 4)
        XCTAssertEqual(replay.finds.last?.completedLines.count, 4)
        XCTAssertEqual(replay.finds.last?.completesBoard, true)
        XCTAssertEqual(replay.completedLineCount, 8)
    }
}
