import Foundation

struct RespondToLinkMessageCommand {
    let message: LinkMessage
}

struct LinkResponse: Equatable {
    let replies: [LinkMessage]
    let appliedRounds: AppliedHuntRounds
}

final class RespondToLinkMessageHandler {
    private let applyHuntRounds: ApplyHuntRoundsHandler
    private let getLinkHunts: GetLinkHuntsHandler

    init(applyHuntRounds: ApplyHuntRoundsHandler, getLinkHunts: GetLinkHuntsHandler) {
        self.applyHuntRounds = applyHuntRounds
        self.getLinkHunts = getLinkHunts
    }

    func handle(_ command: RespondToLinkMessageCommand) -> LinkResponse {
        switch command.message {
        case .hello:
            return LinkResponse(replies: [.hello(app: SaveSyncLink.appName, protocolVersion: SaveSyncLink.protocolVersion), makeHuntsMessage()], appliedRounds: .none)
        case .getHunts:
            return LinkResponse(replies: [makeHuntsMessage()], appliedRounds: .none)
        case .rounds(let events):
            let applied = applyHuntRounds.handle(ApplyHuntRoundsCommand(events: events))
            return LinkResponse(replies: [.ack(applied.handledIds), makeHuntsMessage()], appliedRounds: applied)
        case .hunts, .ack, .unknown:
            return LinkResponse(replies: [], appliedRounds: .none)
        }
    }

    private func makeHuntsMessage() -> LinkMessage {
        return .hunts(getLinkHunts.handle(GetLinkHuntsQuery()))
    }
}
