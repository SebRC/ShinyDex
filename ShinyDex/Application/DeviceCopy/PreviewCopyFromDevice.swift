import Foundation

struct PreviewCopyFromDeviceCommand {
    let device: NearbyDevice
    let completion: (Result<DeviceCopyPreview, Error>) -> Void
}

final class PreviewCopyFromDeviceHandler {
    private let finder: NearbyDeviceFinder
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let getBackupSummary: GetBackupSummaryHandler

    init(finder: NearbyDeviceFinder, catchRepository: CatchRepository, pokemonRepository: PokemonRepository, getBackupSummary: GetBackupSummaryHandler) {
        self.finder = finder
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.getBackupSummary = getBackupSummary
    }

    func handle(_ command: PreviewCopyFromDeviceCommand) {
        finder.downloadData(from: command.device.id) { result in
            command.completion(result.flatMap { data in
                Result { try self.makePreview(of: data, from: command.device) }
            })
        }
    }

    func makePreview(of data: Data, from device: NearbyDevice) throws -> DeviceCopyPreview {
        let summary = try getBackupSummary.handle(GetBackupSummaryQuery(data: data))
        let document = try BackupDocument.decode(from: data)
        let loss = ReplacementLoss.calculate(
            currentCatchIds: Set(catchRepository.getAll().filter { !$0.isFailed }.map { $0.id }),
            incomingCatchIds: Set(document.catches.filter { !$0.isFailed }.map { $0.id }),
            currentEncountersByNumber: Dictionary(pokemonRepository.getAll().map { ($0.number, $0.encounters) }, uniquingKeysWith: max),
            incomingEncountersByNumber: Dictionary(document.pokemon.map { ($0.number, $0.encounters) }, uniquingKeysWith: max))
        return DeviceCopyPreview(deviceName: device.name, data: data, summary: summary,
                                 lostCatchCount: loss.catchCount, lostEncounterCount: loss.encounterCount)
    }
}
