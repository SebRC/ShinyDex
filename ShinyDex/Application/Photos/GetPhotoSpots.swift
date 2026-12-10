import Foundation

struct GetPhotoSpotsQuery {}

final class GetPhotoSpotsHandler {
    private let catalog: PhotoSpotCatalog

    init(catalog: PhotoSpotCatalog) {
        self.catalog = catalog
    }

    func handle(_ query: GetPhotoSpotsQuery) -> [PhotoSpotSummary] {
        return catalog.spots.map(PhotoSpotSummary.init(of:))
    }
}
