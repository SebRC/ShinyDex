import Foundation

extension Notification.Name {
    static let saveSyncRoundsApplied = Notification.Name("saveSyncRoundsApplied")
    static let saveSyncLinkStatusChanged = Notification.Name("saveSyncLinkStatusChanged")
}

extension Notification {
    static let reachedMilestonesKey = "reachedMilestones"

    var reachedMilestones: [ReachedMilestone] {
        return userInfo?[Notification.reachedMilestonesKey] as? [ReachedMilestone] ?? []
    }
}

final class SaveSyncLinkCoordinator {
    static let folderCheckInterval: TimeInterval = 30
    static let huntsPushDelay: TimeInterval = 0.3
    static let huntsPublishDelay: TimeInterval = 3

    private let container: AppContainer
    private let server: SaveSyncLinkServer
    private var folderTimer: Timer?
    private var pendingPush: DispatchWorkItem?
    private var pendingPublish: DispatchWorkItem?
    private var lastPushedSnapshot: LinkHuntsSnapshot?
    private var lastPublishedSnapshot: LinkHuntsSnapshot?
    private var isActive = false

    init(container: AppContainer, server: SaveSyncLinkServer) {
        self.container = container
        self.server = server
        server.onMessage = { [weak self] message, connectionId in
            self?.respond(to: message, from: connectionId)
        }
        server.onStatusChange = {
            NotificationCenter.default.post(name: .saveSyncLinkStatusChanged, object: nil)
        }
        container.storeChangeObserver.onChange = { [weak self] in
            self?.storeChanged()
        }
    }

    func becomeActive() {
        isActive = true
        server.start()
        receiveFolderRounds()
        publishHuntsIfChanged(force: true)
        folderTimer?.invalidate()
        folderTimer = Timer.scheduledTimer(withTimeInterval: SaveSyncLinkCoordinator.folderCheckInterval, repeats: true) { [weak self] _ in
            self?.receiveFolderRounds()
        }
    }

    func resignActive() {
        isActive = false
        folderTimer?.invalidate()
        folderTimer = nil
        pendingPush?.cancel()
        server.stop()
        lastPushedSnapshot = nil
    }

    private func respond(to message: LinkMessage, from connectionId: UUID) {
        let response = container.respondToLinkMessage.handle(RespondToLinkMessageCommand(message: message))
        response.replies.forEach { server.send($0, to: connectionId) }
        roundsApplied(response.appliedRounds)
    }

    private func receiveFolderRounds() {
        let applied = container.receiveFolderRounds.handle(ReceiveFolderRoundsCommand())
        roundsApplied(applied)
    }

    private func roundsApplied(_ applied: AppliedHuntRounds) {
        guard applied.newEventCount > 0 else { return }
        container.coreDataStack.saveIfNeeded()
        NotificationCenter.default.post(name: .saveSyncRoundsApplied, object: nil,
                                        userInfo: [Notification.reachedMilestonesKey: applied.milestones])
        NotificationCenter.default.post(name: .saveSyncLinkStatusChanged, object: nil)
        publishHuntsIfChanged(force: false)
    }

    private func storeChanged() {
        guard isActive else { return }
        pendingPush?.cancel()
        let push = DispatchWorkItem { [weak self] in self?.pushHuntsIfChanged() }
        pendingPush = push
        DispatchQueue.main.asyncAfter(deadline: .now() + SaveSyncLinkCoordinator.huntsPushDelay, execute: push)

        pendingPublish?.cancel()
        let publish = DispatchWorkItem { [weak self] in self?.publishHuntsIfChanged(force: false) }
        pendingPublish = publish
        DispatchQueue.main.asyncAfter(deadline: .now() + SaveSyncLinkCoordinator.huntsPublishDelay, execute: publish)
    }

    private func pushHuntsIfChanged() {
        guard server.connectedDeviceCount > 0 else { return }
        let snapshot = container.getLinkHunts.handle(GetLinkHuntsQuery())
        guard snapshot != lastPushedSnapshot else { return }
        lastPushedSnapshot = snapshot
        server.broadcast(.hunts(snapshot))
    }

    private func publishHuntsIfChanged(force: Bool) {
        pendingPublish?.cancel()
        let snapshot = container.getLinkHunts.handle(GetLinkHuntsQuery())
        guard force || snapshot != lastPublishedSnapshot else { return }
        if container.publishLinkHunts.handle(PublishLinkHuntsCommand(snapshot: snapshot)) {
            lastPublishedSnapshot = snapshot
        }
    }
}
