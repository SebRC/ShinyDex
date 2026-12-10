import Foundation

struct GetPhotosQuery {}

final class GetPhotosHandler {
    private let photoRepository: PhotoRepository
    private let catchRepository: CatchRepository
    private let pokemonRepository: PokemonRepository
    private let catalog: PhotoSpotCatalog
    private let forms: PokemonForms
    private let genders: PokemonGenders
    private let keyValueStore: KeyValueStore

    init(photoRepository: PhotoRepository, catchRepository: CatchRepository, pokemonRepository: PokemonRepository, catalog: PhotoSpotCatalog, forms: PokemonForms,
         genders: PokemonGenders, keyValueStore: KeyValueStore) {
        self.photoRepository = photoRepository
        self.catchRepository = catchRepository
        self.pokemonRepository = pokemonRepository
        self.catalog = catalog
        self.forms = forms
        self.genders = genders
        self.keyValueStore = keyValueStore
    }

    func handle(_ query: GetPhotosQuery) -> PhotoAlbum {
        let mapper = PhotoSummaryMapper(catalog: catalog, catches: catchRepository.getAll(),
                                        mapper: CatchSummaryMapper(allPokemon: pokemonRepository.getAll(), forms: forms, genders: genders))
        let photos = photoRepository.getAll()
            .sorted { $0.takenDate > $1.takenDate }
            .compactMap(mapper.makeSummary)
        return PhotoAlbum(photos: photos, isPlayerFemale: keyValueStore.getBool(forKey: JourneyPlaybackKeys.isPlayerFemale))
    }
}
