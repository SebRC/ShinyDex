import XCTest
@testable import ShinyDex

final class TransferRulesTests: XCTestCase {
    private let bulbasaur = 0
    private let chikorita = 151
    private let treecko = 251
    private let turtwig = 386
    private let sprigatito = 905

    func test_movingForward_followsTheTransferChain() {
        XCTAssertTrue(TransferRules.canMove(number: treecko, from: .Emerald, to: .Platinum), "Pal Park")
        XCTAssertTrue(TransferRules.canMove(number: turtwig, from: .Heartgold, to: .Black), "Poké Transfer")
        XCTAssertTrue(TransferRules.canMove(number: turtwig, from: .Black2, to: .X), "Poké Transporter and Bank")
        XCTAssertTrue(TransferRules.canMove(number: turtwig, from: .Ruby, to: .Sun))
        XCTAssertTrue(TransferRules.canMove(number: turtwig, from: .Moon, to: .Sword), "Pokémon HOME")
    }

    func test_movingToAnOlderGeneration_isNotAllowed() {
        XCTAssertFalse(TransferRules.canMove(number: bulbasaur, from: .Platinum, to: .Emerald))
        XCTAssertFalse(TransferRules.canMove(number: bulbasaur, from: .Sun, to: .X))
        XCTAssertFalse(TransferRules.canMove(number: bulbasaur, from: .Sword, to: .UltraSun))
        XCTAssertFalse(TransferRules.canMove(number: bulbasaur, from: .FireRed, to: .Crystal))
    }

    func test_tradesWithinAGeneration_areAllowed_whenTheSpeciesExistsThere() {
        XCTAssertTrue(TransferRules.canMove(number: turtwig, from: .Platinum, to: .Heartgold))
        XCTAssertTrue(TransferRules.canMove(number: treecko, from: .Emerald, to: .FireRed))
        XCTAssertTrue(TransferRules.canMove(number: turtwig, from: .Platinum, to: .Platinum), "Another save file of the same game")
    }

    func test_theTimeCapsule_joinsTheFirstTwoGenerations_forKantoSpecies() {
        XCTAssertTrue(TransferRules.canMove(number: bulbasaur, from: .Gold, to: .Red))
        XCTAssertFalse(TransferRules.canMove(number: chikorita, from: .Gold, to: .Red))
        XCTAssertTrue(TransferRules.canMove(number: bulbasaur, from: .Yellow, to: .Crystal))
    }

    func test_theFirstTwoGenerations_skipStraightToTheSeventh() {
        XCTAssertFalse(TransferRules.canMove(number: bulbasaur, from: .Red, to: .Ruby))
        XCTAssertFalse(TransferRules.canMove(number: bulbasaur, from: .Crystal, to: .Y))
        XCTAssertTrue(TransferRules.canMove(number: chikorita, from: .Crystal, to: .UltraMoon))
    }

    func test_letsGo_onlyTradesWithLetsGo_andSendsToHome() {
        XCTAssertTrue(TransferRules.canMove(number: bulbasaur, from: .LetsGoPikachu, to: .LetsGoEevee))
        XCTAssertTrue(TransferRules.canMove(number: bulbasaur, from: .LetsGoEevee, to: .Shield))
        XCTAssertFalse(TransferRules.canMove(number: bulbasaur, from: .LetsGoEevee, to: .Sun))
        XCTAssertFalse(TransferRules.canMove(number: bulbasaur, from: .Moon, to: .LetsGoPikachu))
    }

    func test_homeGames_shareBothWays_butNotSpeciesFromLaterGenerations() {
        XCTAssertTrue(TransferRules.canMove(number: turtwig, from: .Scarlet, to: .BrilliantDiamond))
        XCTAssertFalse(TransferRules.canMove(number: sprigatito, from: .Scarlet, to: .Sword))
    }
}
