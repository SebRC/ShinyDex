import Foundation
import Network

enum DeviceCopyNetwork {
    static let bonjourType = "_shinydex-copy._tcp"
    static let installIdKey = "installId"
    static let lengthPrefixSize = 8

    static let installId: String = {
        let key = "deviceCopyInstallId"
        if let existing = UserDefaults.standard.string(forKey: key) {
            return existing
        }
        let created = UUID().uuidString
        UserDefaults.standard.set(created, forKey: key)
        return created
    }()

    static func makeLengthPrefix(for data: Data) -> Data {
        var length = UInt64(data.count).bigEndian
        return Data(bytes: &length, count: lengthPrefixSize)
    }

    static func readLength(from prefix: Data) -> Int {
        return Int(prefix.prefix(lengthPrefixSize).reduce(UInt64(0)) { ($0 << 8) | UInt64($1) })
    }
}

final class DeviceCopyServer {
    private let queue = DispatchQueue(label: "ShinyDex.DeviceCopyServer")
    private let makeData: () -> Data?
    private var listener: NWListener?

    init(makeData: @escaping () -> Data?) {
        self.makeData = makeData
    }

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
        }
    }

    private func startListening() {
        guard let listener = try? NWListener(using: .tcp) else { return }
        let txtRecord = NWTXTRecord([DeviceCopyNetwork.installIdKey: DeviceCopyNetwork.installId])
        listener.service = NWListener.Service(type: DeviceCopyNetwork.bonjourType, txtRecord: txtRecord)
        listener.newConnectionHandler = { [weak self] connection in
            self?.serve(connection)
        }
        listener.stateUpdateHandler = { [weak self, weak listener] state in
            guard let self = self, let listener = listener, listener === self.listener, case .failed = state else { return }
            listener.cancel()
            self.listener = nil
            self.queue.asyncAfter(deadline: .now() + 3) {
                if self.listener == nil { self.startListening() }
            }
        }
        self.listener = listener
        listener.start(queue: queue)
    }

    private func serve(_ connection: NWConnection) {
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.send(to: connection)
            case .failed:
                connection.cancel()
            default:
                break
            }
        }
        connection.start(queue: queue)
    }

    private func send(to connection: NWConnection) {
        let data = DispatchQueue.main.sync { makeData() }
        guard let data = data else {
            connection.cancel()
            return
        }
        connection.send(content: DeviceCopyNetwork.makeLengthPrefix(for: data) + data, isComplete: true, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}

final class BonjourNearbyDeviceFinder: NearbyDeviceFinder {
    static let downloadTimeout: TimeInterval = 60

    private(set) var devices = [NearbyDevice]()
    private let queue = DispatchQueue(label: "ShinyDex.NearbyDeviceFinder")
    private var browser: NWBrowser?
    private var endpointsById = [String: NWEndpoint]()
    private var onChange: (() -> Void)?

    func startFinding(onChange: @escaping () -> Void) {
        self.onChange = onChange
        guard browser == nil else { return }
        let browser = NWBrowser(for: .bonjourWithTXTRecord(type: DeviceCopyNetwork.bonjourType, domain: nil), using: .tcp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            self?.update(with: results)
        }
        self.browser = browser
        browser.start(queue: queue)
    }

    func stopFinding() {
        browser?.cancel()
        browser = nil
        onChange = nil
        devices = []
        endpointsById = [:]
    }

    func downloadData(from deviceId: String, completion: @escaping (Result<Data, Error>) -> Void) {
        guard let endpoint = endpointsById[deviceId] else {
            completion(.failure(NearbyDeviceDownloadError.deviceNotFound))
            return
        }
        DeviceCopyDownload(endpoint: endpoint, timeout: BonjourNearbyDeviceFinder.downloadTimeout) { result in
            DispatchQueue.main.async { completion(result) }
        }.start()
    }

    private func update(with results: Set<NWBrowser.Result>) {
        var endpoints = [String: NWEndpoint]()
        var found = [NearbyDevice]()
        for result in results {
            guard case let .service(name, _, _, _) = result.endpoint else { continue }
            if case let .bonjour(txtRecord) = result.metadata, txtRecord[DeviceCopyNetwork.installIdKey] == DeviceCopyNetwork.installId {
                continue
            }
            endpoints[name] = result.endpoint
            found.append(NearbyDevice(id: name, name: name))
        }
        DispatchQueue.main.async {
            guard self.browser != nil else { return }
            self.endpointsById = endpoints
            self.devices = found
            self.onChange?()
        }
    }
}

final class DeviceCopyDownload {
    private let connection: NWConnection
    private let timeout: TimeInterval
    private let completion: (Result<Data, Error>) -> Void
    private let queue = DispatchQueue(label: "ShinyDex.DeviceCopyDownload")
    private var received = Data()
    private var isFinished = false

    init(endpoint: NWEndpoint, timeout: TimeInterval, completion: @escaping (Result<Data, Error>) -> Void) {
        connection = NWConnection(to: endpoint, using: .tcp)
        self.timeout = timeout
        self.completion = completion
    }

    func start() {
        connection.stateUpdateHandler = { [self] state in
            switch state {
            case .ready:
                receive()
            case .failed, .waiting:
                finish(.failure(NearbyDeviceDownloadError.connectionFailed))
            default:
                break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + timeout) { [self] in
            finish(.failure(NearbyDeviceDownloadError.connectionFailed))
        }
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1024 * 1024) { [self] data, _, isComplete, error in
            if let data = data {
                received.append(data)
            }
            if let payload = completePayload() {
                finish(.success(payload))
            }
            else if isComplete || error != nil {
                finish(.failure(NearbyDeviceDownloadError.connectionFailed))
            }
            else {
                receive()
            }
        }
    }

    private func completePayload() -> Data? {
        let prefixSize = DeviceCopyNetwork.lengthPrefixSize
        guard received.count >= prefixSize else { return nil }
        let length = DeviceCopyNetwork.readLength(from: received)
        guard received.count >= prefixSize + length else { return nil }
        return received.subdata(in: received.startIndex + prefixSize ..< received.startIndex + prefixSize + length)
    }

    private func finish(_ result: Result<Data, Error>) {
        guard !isFinished else { return }
        isFinished = true
        connection.stateUpdateHandler = nil
        connection.cancel()
        completion(result)
    }
}
