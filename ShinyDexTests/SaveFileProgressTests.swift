import XCTest
@testable import ShinyDex

final class SaveFileProgressTests: XCTestCase {
    private var saveFiles: InMemorySaveFileRepository!
    private var now = Date(timeIntervalSince1970: 1_764_000_000)
    private let catalog = MilestoneCatalog(milestonesByGame: [
        .Platinum: GameMilestones(milestones: [
            Milestone(id: "coal-badge", section: .badges, title: "Coal Badge", detail: "Roark", imageName: "badge-coal"),
            Milestone(id: "forest-badge", section: .badges, title: "Forest Badge", detail: "Gardenia"),
            Milestone(id: "champion", section: .league, title: "Cynthia", detail: "Champion"),
            Milestone(id: "legendary-giratina", section: .legendaries, title: "Giratina"),
            Milestone(id: "star-platinum-flag", section: .trainerCard, title: "Platinum flag in the Underground")
        ], starMilestoneIds: ["champion", "star-platinum-flag"])
    ])

    override func setUp() {
        saveFiles = InMemorySaveFileRepository()
    }

    private func createSaveFile(_ game: Games) -> SaveFileID {
        let saveFile = SaveFile(game: game, createdDate: now)
        saveFiles.save(saveFile)
        return SaveFileID(rawValue: saveFile.id)
    }

    private func getProgress(_ saveFileId: SaveFileID) -> SaveFileProgress? {
        return GetSaveFileProgressHandler(saveFileRepository: saveFiles, catalog: catalog).handle(GetSaveFileProgressQuery(saveFileId: saveFileId))
    }

    private func setMilestone(_ saveFileId: SaveFileID, _ milestoneId: String, isCompleted: Bool = true, on date: Date? = nil) {
        SetSaveFileMilestoneHandler(saveFileRepository: saveFiles, catalog: catalog)
            .handle(SetSaveFileMilestoneCommand(saveFileId: saveFileId, milestoneId: MilestoneID(rawValue: milestoneId), isCompleted: isCompleted, completedDate: date))
    }

    // MARK: Domain

    func test_completeMilestone_withOrWithoutADate_canBeRedated_andRemoved() {
        var saveFile = SaveFile(game: .Platinum)
        let first = Date(timeIntervalSince1970: 100), later = Date(timeIntervalSince1970: 200)

        saveFile.completeMilestone("coal-badge", on: nil)
        XCTAssertEqual(saveFile.completedMilestoneIds, ["coal-badge"])
        XCTAssertEqual(saveFile.completedMilestones, [:])

        saveFile.completeMilestone("coal-badge", on: first)
        saveFile.completeMilestone("champion", on: later)
        XCTAssertEqual(saveFile.completedMilestones, ["coal-badge": first, "champion": later])
        XCTAssertEqual(saveFile.undatedMilestoneIds, [])

        saveFile.completeMilestone("champion", on: nil)
        saveFile.removeMilestone("coal-badge")
        XCTAssertEqual(saveFile.completedMilestones, [:])
        XCTAssertEqual(saveFile.completedMilestoneIds, ["champion"])
    }

    func test_completedMilestones_encodeAndDecode_withUndatedOnes_andEmptyOrBrokenTextMeansNone() {
        let milestones = ["coal-badge": Date(timeIntervalSince1970: 1_764_000_000.5), "champion": Date(timeIntervalSince1970: 1_765_000_000)]
        let text = SaveFile.encodeCompletedMilestones(milestones, undatedIds: ["star-platinum-flag"])

        XCTAssertEqual(SaveFile.decodeCompletedMilestones(text), milestones)
        XCTAssertEqual(SaveFile.decodeUndatedMilestoneIds(text), ["star-platinum-flag"])
        XCTAssertEqual(SaveFile.decodeCompletedMilestones(#"{"zephyr-badge":1764000000}"#), ["zephyr-badge": Date(timeIntervalSince1970: 1_764_000_000)])
        XCTAssertNil(SaveFile.encodeCompletedMilestones([:]))
        XCTAssertEqual(SaveFile.decodeCompletedMilestones(nil), [:])
        XCTAssertEqual(SaveFile.decodeCompletedMilestones("not json"), [:])
        XCTAssertEqual(SaveFile.decodeUndatedMilestoneIds("not json"), [])
    }

    func test_stars_countOnlyTheGamesStarMilestones() {
        let milestones = catalog.findMilestones(for: .Platinum)

        XCTAssertEqual(milestones.stars.map { $0.id }, ["champion", "star-platinum-flag"])
        XCTAssertEqual(milestones.countEarnedStars(completedIds: ["coal-badge", "champion"]), 1)
        XCTAssertEqual(catalog.findMilestones(for: .Red), .none)
    }

    // MARK: Handlers

    func test_progress_listsOnlyTheGamesTrainerCardStars() throws {
        let progress = try XCTUnwrap(getProgress(createSaveFile(.Platinum)))

        XCTAssertEqual(progress.stars.map { $0.title }, ["Cynthia", "Platinum flag in the Underground"])
        XCTAssertEqual(progress.stars.first?.detail, "Champion")
        XCTAssertEqual(progress.earnedStars, 0)
        XCTAssertFalse(progress.isEmpty)
    }

    func test_earningStars_keepsTheChosenDateOrNone_andEarnsStars() throws {
        let saveFileId = createSaveFile(.Platinum)

        setMilestone(saveFileId, "champion", on: now)
        setMilestone(saveFileId, "star-platinum-flag")

        var progress = try XCTUnwrap(getProgress(saveFileId))
        XCTAssertEqual(progress.stars.map { $0.isCompleted }, [true, true])
        XCTAssertEqual(progress.stars.map { $0.completedDate }, [now, nil])
        XCTAssertEqual(progress.earnedStars, 2)

        setMilestone(saveFileId, "star-platinum-flag", on: now.addingTimeInterval(3600))
        progress = try XCTUnwrap(getProgress(saveFileId))
        XCTAssertEqual(progress.stars[1].completedDate, now.addingTimeInterval(3600))
        XCTAssertEqual(progress.earnedStars, 2)

        setMilestone(saveFileId, "star-platinum-flag", isCompleted: false)

        setMilestone(saveFileId, "champion", isCompleted: false)
        XCTAssertEqual(getProgress(saveFileId)?.earnedStars, 0)
    }

    func test_setMilestone_ignoresMilestonesFromAnotherGame_andUnknownSaveFiles() {
        let saveFileId = createSaveFile(.Platinum)

        setMilestone(saveFileId, "zephyr-badge")
        setMilestone(SaveFileID(rawValue: UUID()), "coal-badge")

        XCTAssertEqual(saveFiles.stored.first?.completedMilestones, [:])
    }

    func test_progress_ofAGameWithoutStars_isEmpty_andOfAMissingSaveFile_isNil() {
        XCTAssertEqual(getProgress(createSaveFile(.Red))?.isEmpty, true)
        XCTAssertNil(getProgress(SaveFileID(rawValue: UUID())))
    }

    // MARK: Bundled milestones

    func test_bundledMilestones_coverEveryGame_withUniqueIds_andStarsFromTheirOwnList() {
        let bundled = MilestoneCatalogLoader.load(from: BundleResourceLoader(bundle: Bundle(for: AppContainer.self)))

        for game in Games.allCases {
            let milestones = bundled.findMilestones(for: game)
            XCTAssertFalse(milestones.isEmpty, "\(game) has milestones")
            XCTAssertEqual(Set(milestones.milestones.map { $0.id }).count, milestones.milestones.count, "\(game) ids are unique")
            XCTAssertEqual(milestones.stars.count, milestones.starMilestoneIds.count, "\(game) stars point at its milestones")
        }
    }

    func test_bundledMilestones_followEachGamesOwnList() {
        let bundled = MilestoneCatalogLoader.load(from: BundleResourceLoader(bundle: Bundle(for: AppContainer.self)))
        let heartGold = bundled.findMilestones(for: .Heartgold), soulSilver = bundled.findMilestones(for: .SoulSilver)
        let platinum = bundled.findMilestones(for: .Platinum)

        XCTAssertEqual(heartGold.findMilestones(in: .badges).count, 16)
        XCTAssertNotNil(heartGold.findMilestone("legendary-kyogre"))
        XCTAssertNil(soulSilver.findMilestone("legendary-kyogre"))
        XCTAssertNotNil(soulSilver.findMilestone("legendary-groudon"))
        XCTAssertEqual(heartGold.stars.count, 5)
        XCTAssertEqual(platinum.findMilestones(in: .badges).map { $0.detail }.prefix(3), ["Roark", "Gardenia", "Fantina"])
        XCTAssertEqual(bundled.findMilestones(for: .White).findMilestone("legend-badge")?.detail, "Iris")
        XCTAssertEqual(bundled.findMilestones(for: .Emerald).stars.count, 4)
        XCTAssertEqual(bundled.findMilestones(for: .X).stars.count, 3)
        XCTAssertTrue(bundled.findMilestones(for: .Red).stars.isEmpty)
    }

    func test_bundledBadges_eachShowTheirOwnGamesBadgeImage() {
        let bundle = Bundle(for: AppContainer.self)
        let bundled = MilestoneCatalogLoader.load(from: BundleResourceLoader(bundle: bundle))

        for game in Games.allCases {
            for badge in bundled.findMilestones(for: game).findMilestones(in: .badges) {
                let imageName = badge.imageName ?? ""
                XCTAssertNotNil(UIImage(named: imageName, in: bundle, compatibleWith: nil), "\(game) \(badge.id) has an image")
            }
        }
        XCTAssertEqual(bundled.findMilestones(for: .Sword).findMilestone("fairy-badge")?.imageName, "badge-galar-fairy")
        XCTAssertEqual(bundled.findMilestones(for: .X).findMilestone("fairy-badge")?.imageName, "badge-fairy")
        XCTAssertEqual(bundled.findMilestones(for: .Scarlet).findMilestone("bug-badge")?.imageName, "badge-paldea-katy")
        XCTAssertEqual(bundled.findMilestones(for: .Heartgold).findMilestone("kanto-boulder-badge")?.imageName, "badge-boulder")
    }
}
