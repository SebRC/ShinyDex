import Foundation

struct GetSafariObjectGuideQuery {}

struct SafariObjectGuide: Equatable {
    struct WorthChange: Equatable {
        let days: Int
        let pointsPerObject: Int
    }

    struct Group: Equatable {
        let type: SafariObjectType
        let objects: [SafariObject]
        let worthChanges: [WorthChange]
    }

    let groups: [Group]
    let maximumObjects: Int
}

final class GetSafariObjectGuideHandler {
    func handle(_ query: GetSafariObjectGuideQuery) -> SafariObjectGuide {
        let groups = SafariObjectType.allCases.map { type in
            SafariObjectGuide.Group(type: type, objects: type.objects,
                                    worthChanges: SafariObjectPoints.findWorthChanges(of: type).map { SafariObjectGuide.WorthChange(days: $0.days, pointsPerObject: $0.pointsPerObject) })
        }
        return SafariObjectGuide(groups: groups, maximumObjects: SafariAreaSetup.maximumObjects)
    }
}
