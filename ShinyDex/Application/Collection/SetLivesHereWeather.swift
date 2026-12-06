import Foundation

struct SetLivesHereWeatherCommand {
    let saveFileId: SaveFileID
    let weather: LivesHereWeather
}

final class SetLivesHereWeatherHandler {
    private let saveFileRepository: SaveFileRepository

    init(saveFileRepository: SaveFileRepository) {
        self.saveFileRepository = saveFileRepository
    }

    func handle(_ command: SetLivesHereWeatherCommand) {
        guard var saveFile = saveFileRepository.getAll().first(where: { $0.id == command.saveFileId.rawValue }), saveFile.weather != command.weather else { return }
        saveFile.weather = command.weather
        saveFileRepository.save(saveFile)
    }
}
