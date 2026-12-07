import Foundation
import Network

final class SaveSyncLinkServer: LinkConnectionStatus {
    var onMessage: ((LinkMessage, UUID) -> Void)?
    var onStatusChange: (() -> Void)?

    private(set) var isListening = false
    private(set) var connectedDeviceCount = 0

    private let queue = DispatchQueue(label: "ShinyDex.SaveSyncLink")
    private var listener: NWListener?
    private var connections = [UUID: NWConnection]()
    private var lineBuffers = [UUID: LineBuffer]()
    private var readyConnectionIds = Set<UUID>()

    func start() {
        queue.async {
            guard self.listener == nil else { return }
            self.startListening()
        }
    }

    func stop() {
        queue.async {
            self.listener?.cancel()
            self.listener = nil
            self.connections.values.forEach { $0.cancel() }
            self.connections.removeAll()
            self.lineBuffers.removeAll()
            self.readyConnectionIds.removeAll()
            self.publishStatus(isListening: false)
        }
    }

    func send(_ message: LinkMessage, to connectionId: UUID) {
        queue.async {
            guard let connection = self.connections[connectionId], let line = try? message.encodeLine() else { return }
            connection.send(content: line, completion: .contentProcessed { _ in })
        }
    }

    func broadcast(_ message: LinkMessage) {
        queue.async {
            guard let line = try? message.encodeLine() else { return }
            for id in self.readyConnectionIds {
                self.connections[id]?.send(content: line, completion: .contentProcessed { _ in })
            }
        }
    }

    // MARK: On queue

    private func startListening() {
        guard let listener = try? NWListener(using: .tcp) else {
            publishStatus(isListening: false)
            return
        }
        listener.service = NWListener.Service(type: SaveSyncLink.bonjourType)
        listener.newConnectionHandler = { [weak self] connection in
            self?.accept(connection)
        }
        listener.stateUpdateHandler = { [weak self, weak listener] state in
            guard let self = self, let listener = listener, listener === self.listener else { return }
            switch state {
            case .ready:
                self.publishStatus(isListening: true)
            case .failed:
                listener.cancel()
                self.listener = nil
                self.publishStatus(isListening: false)
                self.queue.asyncAfter(deadline: .now() + 3) {
                    if self.listener == nil { self.startListening() }
                }
            default:
                break
            }
        }
        self.listener = listener
        listener.start(queue: queue)
    }

    private func accept(_ connection: NWConnection) {
        let id = UUID()
        connections[id] = connection
        lineBuffers[id] = LineBuffer()
        connection.stateUpdateHandler = { [weak self] state in
            guard let self = self else { return }
            switch state {
            case .ready:
                self.readyConnectionIds.insert(id)
                self.publishStatus(isListening: self.listener != nil)
                self.receive(on: connection, id: id)
            case .failed, .cancelled:
                self.drop(id)
            default:
                break
            }
        }
        connection.start(queue: queue)
    }

    private func receive(on connection: NWConnection, id: UUID) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            guard let self = self, self.connections[id] != nil else { return }
            if let data = data, !data.isEmpty {
                let lines = self.lineBuffers[id]?.append(data) ?? []
                let messages = lines.compactMap { try? LinkMessage.decode(line: $0) }
                if !messages.isEmpty {
                    DispatchQueue.main.async {
                        messages.forEach { self.onMessage?($0, id) }
                    }
                }
            }
            if isComplete || error != nil {
                self.drop(id)
            }
            else {
                self.receive(on: connection, id: id)
            }
        }
    }

    private func drop(_ id: UUID) {
        guard let connection = connections.removeValue(forKey: id) else { return }
        connection.cancel()
        lineBuffers[id] = nil
        readyConnectionIds.remove(id)
        publishStatus(isListening: listener != nil)
    }

    private func publishStatus(isListening: Bool) {
        let connectedDeviceCount = readyConnectionIds.count
        DispatchQueue.main.async {
            guard self.isListening != isListening || self.connectedDeviceCount != connectedDeviceCount else { return }
            self.isListening = isListening
            self.connectedDeviceCount = connectedDeviceCount
            self.onStatusChange?()
        }
    }
}
