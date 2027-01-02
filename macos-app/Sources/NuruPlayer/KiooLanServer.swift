// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 7.3: Opt-in local-LAN Bonjour (`_nuru._tcp`) HTTP server for paired Kioo handoff.
// Data-only interop matching Kioo `NuruHandoffClient`:
//   POST /kioo/session
//   GET  /kioo/luts
//   GET  /kioo/luts?name=<file>.cube
//   GET  /kioo/reference

import Darwin
import Foundation
import Network
import NuruCore

public final class KiooLanServer: @unchecked Sendable {
    public static let defaultPort: UInt16 = 49200
    public static let bonjourType = "_nuru._tcp"
    public static let maxSessionBytes = 8 * 1024 * 1024
    public static let maxLutBytes = 8 * 1024 * 1024
    public static let maxReferenceBytes = 20 * 1024 * 1024
    public static let maxConcurrentConnections = 8
    public static let readTimeoutSeconds: TimeInterval = 10.0

    private final class RequestBuffer {
        var data = Data()
        var headerEnd: Int?
        var contentLength = 0
        var headersVerified = false
        var timeoutWork: DispatchWorkItem?
        var closed = false
    }

    private let queue = DispatchQueue(label: "baraka.nuru.kioo-lan")
    private let lock = NSLock()
    private var listener: NWListener?
    private var activeConnections: Int = 0
    private var badPinTimestamps: [Date] = []
    private var _port: UInt16 = 0
    private var _token: String
    private var _isRunning = false
    private var _bonjourActive = false
    private var _lastError: String?

    public let inboxDir: URL
    public let serviceName: String
    public let advertiseBonjour: Bool
    public var lutProvider: @Sendable () -> [LutEntry]
    public var referencePNGProvider: @Sendable (@escaping @Sendable (Data?) -> Void) -> Void
    public var onSessionReceived: (@Sendable (KiooSessionLoadResult) -> Void)?
    public var onStateChanged: (@Sendable () -> Void)?

    public init(
        inboxDir: URL? = nil,
        serviceName: String = Host.current().localizedName ?? "Nuru Studio",
        token: String? = nil,
        advertiseBonjour: Bool = true,
        lutProvider: @escaping @Sendable () -> [LutEntry] = { LutLibrary.scan() },
        referencePNGProvider: @escaping @Sendable (@escaping @Sendable (Data?) -> Void) -> Void = { $0(nil) }
    ) {
        self.inboxDir = inboxDir ?? SessionStore.supportDirectory.appendingPathComponent("KiooInbox", isDirectory: true)
        self.serviceName = serviceName
        self._token = token.flatMap { $0.trimmingCharacters(in: .whitespaces).count >= 4 ? $0.trimmingCharacters(in: .whitespaces) : nil }
            ?? Self.generateToken()
        self.advertiseBonjour = advertiseBonjour
        self.lutProvider = lutProvider
        self.referencePNGProvider = referencePNGProvider
    }

    deinit {
        stop()
    }

    public var isRunning: Bool {
        lock.lock(); defer { lock.unlock() }
        return _isRunning
    }

    public var port: UInt16 {
        lock.lock(); defer { lock.unlock() }
        return _port
    }

    public var token: String {
        lock.lock(); defer { lock.unlock() }
        return _token
    }

    public var bonjourActive: Bool {
        lock.lock(); defer { lock.unlock() }
        return _bonjourActive
    }

    public var lastError: String? {
        lock.lock(); defer { lock.unlock() }
        return _lastError
    }

    public static func generateToken() -> String {
        String(format: "%06d", Int.random(in: 0...999999))
    }

    @discardableResult
    public func regenerateToken() -> String {
        let fresh = Self.generateToken()
        lock.lock()
        _token = fresh
        lock.unlock()
        notifyState()
        return fresh
    }

    public func setToken(_ newToken: String) {
        let trimmed = newToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return }
        lock.lock()
        _token = trimmed
        lock.unlock()
        notifyState()
    }

    public func start(port requestedPort: UInt16 = defaultPort) throws {
        stop()
        try FileManager.default.createDirectory(at: inboxDir, withIntermediateDirectories: true)

        let nwPort: NWEndpoint.Port = requestedPort == 0
            ? .any
            : (NWEndpoint.Port(rawValue: requestedPort) ?? .any)
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        let newListener = try NWListener(using: params, on: nwPort)

        if advertiseBonjour {
            newListener.service = NWListener.Service(name: serviceName, type: Self.bonjourType)
        }

        let readySem = DispatchSemaphore(value: 0)
        final class StartBox: @unchecked Sendable {
            var error: Error?
            var signalled = false
        }
        let box = StartBox()

        newListener.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                let actual = newListener.port?.rawValue ?? requestedPort
                self.lock.lock()
                self._port = actual
                self._isRunning = true
                self._bonjourActive = self.advertiseBonjour
                self._lastError = nil
                self.lock.unlock()
                if !box.signalled { box.signalled = true; readySem.signal() }
                self.notifyState()
            case .failed(let error):
                self.lock.lock()
                self._isRunning = false
                self._bonjourActive = false
                self._lastError = error.localizedDescription
                self.lock.unlock()
                if !box.signalled { box.error = error; box.signalled = true; readySem.signal() }
                self.notifyState()
            case .cancelled:
                self.lock.lock()
                self._isRunning = false
                self._bonjourActive = false
                self.lock.unlock()
                if !box.signalled { box.signalled = true; readySem.signal() }
                self.notifyState()
            default:
                break
            }
        }

        newListener.newConnectionHandler = { [weak self] conn in
            self?.handleConnection(conn)
        }

        lock.lock()
        listener = newListener
        _lastError = nil
        lock.unlock()

        newListener.start(queue: queue)
        _ = readySem.wait(timeout: .now() + 3.0)
        if let err = box.error {
            stop()
            throw err
        }
    }

    public func stop() {
        lock.lock()
        let active = listener
        listener = nil
        _isRunning = false
        _bonjourActive = false
        _port = 0
        lock.unlock()
        active?.cancel()
        notifyState()
    }

    private func notifyState() {
        guard let cb = onStateChanged else { return }
        DispatchQueue.main.async(execute: cb)
    }

    /// Returns local non-loopback IPv4 addresses for display in the pairing UI.
    public static func localIPv4Addresses() -> [String] {
        var results: [String] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return results }
        defer { freeifaddrs(ifaddr) }
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            defer { ptr = current.pointee.ifa_next }
            guard let addr = current.pointee.ifa_addr else { continue }
            guard addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            let flags = Int32(current.pointee.ifa_flags)
            guard (flags & IFF_UP) != 0, (flags & IFF_LOOPBACK) == 0 else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                let ip = host.withUnsafeBufferPointer { buf in
                    buf.baseAddress.map { String(cString: $0) } ?? ""
                }
                if isSafeLocalIP(ip) && !results.contains(ip) {
                    results.append(ip)
                }
            }
        }
        return results
    }

    public static func isSafeLocalIP(_ raw: String) -> Bool {
        var host = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let pct = host.firstIndex(of: "%") { host = String(host[..<pct]) }
        if host.hasPrefix("[") && host.hasSuffix("]") {
            host = String(host.dropFirst().dropLast())
        }
        if host.hasPrefix("::ffff:") {
            host = String(host.dropFirst(7))
        }
        if host == "localhost" || host == "::1" { return true }
        var addr4 = in_addr()
        if inet_pton(AF_INET, host, &addr4) == 1 {
            let bytes = withUnsafeBytes(of: &addr4) { Array($0) }
            guard bytes.count == 4 else { return false }
            let a = bytes[0], b = bytes[1]
            if a == 127 || a == 10 { return true }
            if a == 172 && b >= 16 && b <= 31 { return true }
            if a == 192 && b == 168 { return true }
            if a == 169 && b == 254 { return true }
            return false
        }
        var addr6 = in6_addr()
        if inet_pton(AF_INET6, host, &addr6) == 1 {
            let bytes = withUnsafeBytes(of: &addr6) { Array($0) }
            guard bytes.count == 16 else { return false }
            if bytes.prefix(15).allSatisfy({ $0 == 0 }) && bytes[15] == 1 { return true }
            if (bytes[0] & 0xfe) == 0xfc { return true } // fc00::/7
            if bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80 { return true } // fe80::/10
            return false
        }
        return false
    }

    public static func isSafeCubeFileName(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.hasPrefix("."),
              !trimmed.contains("/"),
              !trimmed.contains("\\"),
              !trimmed.contains(".."),
              !trimmed.contains("\0") else { return false }
        return trimmed.lowercased().hasSuffix(".cube")
    }

    public static func sanitizeSlug(_ raw: String) -> String {
        let allowed = raw.unicodeScalars.map { ch -> Character in
            if CharacterSet.alphanumerics.contains(ch) || ch == "_" || ch == "-" {
                return Character(ch)
            }
            return "_"
        }
        let joined = String(allowed)
            .split(separator: "_", omittingEmptySubsequences: true)
            .joined(separator: "_")
        if joined.isEmpty { return "Kioo_Session" }
        return String(joined.prefix(48))
    }

    private static func constantTimeEqual(_ a: String, _ b: String) -> Bool {
        let ab = Array(a.utf8)
        let bb = Array(b.utf8)
        guard ab.count == bb.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<ab.count {
            diff |= ab[i] ^ bb[i]
        }
        return diff == 0
    }

    // MARK: - Connection handling

    private func isRateLimited() -> Bool {
        let cutoff = Date().addingTimeInterval(-60)
        lock.lock(); defer { lock.unlock() }
        badPinTimestamps.removeAll { $0 < cutoff }
        return badPinTimestamps.count >= 10
    }

    private func recordBadPin() {
        let cutoff = Date().addingTimeInterval(-60)
        lock.lock()
        badPinTimestamps.removeAll { $0 < cutoff }
        badPinTimestamps.append(Date())
        lock.unlock()
    }

    private func releaseConnection() {
        lock.lock()
        activeConnections = max(0, activeConnections - 1)
        lock.unlock()
    }

    private func handleConnection(_ conn: NWConnection) {
        let ip: String
        if case let .hostPort(host, _) = conn.endpoint {
            switch host {
            case .ipv4(let v4): ip = "\(v4)"
            case .ipv6(let v6): ip = "\(v6)"
            case .name(let name, _): ip = name
            @unknown default: ip = ""
            }
        } else {
            ip = ""
        }
        guard !ip.isEmpty && Self.isSafeLocalIP(ip) else {
            conn.start(queue: queue)
            sendResponse(conn, status: 403, reason: "Forbidden", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"LAN/loopback only\"}".utf8))
            return
        }
        lock.lock()
        if activeConnections >= Self.maxConcurrentConnections {
            lock.unlock()
            conn.start(queue: queue)
            sendResponse(conn, status: 503, reason: "Service Unavailable", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Server busy\"}".utf8))
            return
        }
        activeConnections += 1
        lock.unlock()

        conn.start(queue: queue)
        let reqBuf = RequestBuffer()
        let timeout = DispatchWorkItem { [weak self] in
            guard !reqBuf.closed else { return }
            reqBuf.closed = true
            self?.releaseConnection()
            conn.cancel()
        }
        reqBuf.timeoutWork = timeout
        queue.asyncAfter(deadline: .now() + Self.readTimeoutSeconds, execute: timeout)
        readRequest(conn, state: reqBuf)
    }

    private func finishConnection(_ conn: NWConnection, state: RequestBuffer, status: Int, reason: String, contentType: String, body: Data) {
        guard !state.closed else { return }
        state.closed = true
        state.timeoutWork?.cancel()
        state.timeoutWork = nil
        releaseConnection()
        sendResponse(conn, status: status, reason: reason, contentType: contentType, body: body)
    }

    private func readRequest(_ conn: NWConnection, state: RequestBuffer) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { conn.cancel(); return }
            if state.closed { return }
            if error != nil {
                state.closed = true
                state.timeoutWork?.cancel()
                self.releaseConnection()
                conn.cancel()
                return
            }
            if let data, !data.isEmpty {
                state.data.append(data)
            }
            if state.data.count > Self.maxSessionBytes + 65536 {
                self.finishConnection(conn, state: state, status: 413, reason: "Payload Too Large", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Body exceeds 8 MB limit\"}".utf8))
                return
            }

            if state.headerEnd == nil {
                if let range = state.data.range(of: Data("\r\n\r\n".utf8)) {
                    state.headerEnd = range.upperBound
                    let headData = state.data[..<range.lowerBound]
                    let headText = String(data: headData, encoding: .utf8) ?? ""
                    var headers: [String: String] = [:]
                    for line in headText.components(separatedBy: "\r\n").dropFirst() {
                        if let colon = line.firstIndex(of: ":") {
                            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                            let val = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                            headers[key] = val
                        }
                    }
                    // Verify pairing token before buffering up to 8 MB of body.
                    if self.isRateLimited() {
                        self.finishConnection(conn, state: state, status: 429, reason: "Too Many Requests", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Too many failed attempts\"}".utf8))
                        return
                    }
                    let providedToken = headers["x-nuru-token"] ?? ""
                    guard !providedToken.isEmpty, Self.constantTimeEqual(providedToken, self.token) else {
                        self.recordBadPin()
                        self.finishConnection(conn, state: state, status: 401, reason: "Unauthorized", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Invalid pairing token\"}".utf8))
                        return
                    }
                    state.headersVerified = true
                    if let lenStr = headers["content-length"], let len = Int(lenStr) {
                        state.contentLength = max(0, len)
                    }
                    if state.contentLength > Self.maxSessionBytes {
                        self.finishConnection(conn, state: state, status: 413, reason: "Payload Too Large", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Body exceeds 8 MB limit\"}".utf8))
                        return
                    }
                } else if isComplete || state.data.count > 65536 {
                    self.finishConnection(conn, state: state, status: 400, reason: "Bad Request", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Malformed HTTP request\"}".utf8))
                    return
                }
            }

            if let end = state.headerEnd {
                let bodyCount = state.data.count - end
                if bodyCount >= state.contentLength || isComplete {
                    state.timeoutWork?.cancel()
                    state.timeoutWork = nil
                    let raw = state.data
                    state.data = Data()
                    state.closed = true
                    self.releaseConnection()
                    self.routeRequest(conn, raw: raw, headerEnd: end, contentLength: state.contentLength)
                    return
                }
            }
            if isComplete {
                state.closed = true
                state.timeoutWork?.cancel()
                self.releaseConnection()
                conn.cancel()
                return
            }
            self.readRequest(conn, state: state)
        }
    }

    private func routeRequest(_ conn: NWConnection, raw: Data, headerEnd: Int, contentLength: Int) {
        let headEnd = headerEnd - 4
        let headText = String(data: raw[..<headEnd], encoding: .utf8) ?? ""
        let lines = headText.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else {
            sendResponse(conn, status: 400, reason: "Bad Request", contentType: "application/json", body: Data("{\"ok\":false}".utf8))
            return
        }
        let parts = requestLine.split(separator: " ").map(String.init)
        guard parts.count >= 2 else {
            sendResponse(conn, status: 400, reason: "Bad Request", contentType: "application/json", body: Data("{\"ok\":false}".utf8))
            return
        }
        let method = parts[0].uppercased()
        let rawTarget = parts[1]
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let val = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers[key] = val
            }
        }

        let providedToken = headers["x-nuru-token"] ?? ""
        let expectedToken = token
        guard !providedToken.isEmpty, Self.constantTimeEqual(providedToken, expectedToken) else {
            sendResponse(conn, status: 401, reason: "Unauthorized", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Invalid pairing token\"}".utf8))
            return
        }

        let components = URLComponents(string: "http://local\(rawTarget)")
        let path = components?.path ?? rawTarget
        let queryItems = components?.queryItems ?? []
        let bodyEnd = min(raw.count, headerEnd + contentLength)
        let body = raw[headerEnd..<bodyEnd]

        switch (method, path) {
        case ("POST", "/kioo/session"):
            handlePostSession(conn, body: Data(body))
        case ("GET", "/kioo/luts"):
            if let name = queryItems.first(where: { $0.name == "name" })?.value {
                handleGetLut(conn, fileName: name)
            } else {
                handleListLuts(conn)
            }
        case ("GET", "/kioo/reference"):
            handleGetReference(conn)
        default:
            sendResponse(conn, status: 404, reason: "Not Found", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Not found\"}".utf8))
        }
    }

    private func handlePostSession(_ conn: NWConnection, body: Data) {
        guard !body.isEmpty else {
            sendResponse(conn, status: 400, reason: "Bad Request", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Empty body\"}".utf8))
            return
        }
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appendingPathComponent("kioo-in-\(UUID().uuidString).json")
        defer { try? fm.removeItem(at: temp) }
        do {
            try body.write(to: temp, options: .atomic)
            let parsed = try NuruCore.parseKiooSession(path: temp.path)
            let stamp = Self.timestampSlug()
            let folder = inboxDir.appendingPathComponent("\(Self.sanitizeSlug(parsed.sessionName))_\(stamp)", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let target = folder.appendingPathComponent("kioo_session_v1.json")
            try body.write(to: target, options: .atomic)
            let loaded = KiooSessionLoadResult(sessionURL: target, mediaDir: folder, session: parsed)
            if let cb = onSessionReceived {
                DispatchQueue.main.async { cb(loaded) }
            }
            let replyObj: [String: Any] = [
                "ok": true,
                "schema": parsed.schema,
                "session_name": parsed.sessionName,
                "takes": parsed.takes.count,
                "scenes": parsed.scenePlan?.scenes.count ?? 0,
                "sequence_blocks": parsed.sequenceBlocks.count,
                "beats": parsed.sequenceBlocks.reduce(0) { $0 + $1.beats.count },
                "moodboards": parsed.moodboards.count,
                "gallery_items": parsed.galleryItems.count,
                "media_edits": parsed.mediaEdits.count,
                "recipes": parsed.galleryItems.filter { $0.mediaEditMeta != nil }.count,
            ]
            let replyData = (try? JSONSerialization.data(withJSONObject: replyObj)) ?? Data("{\"ok\":true}".utf8)
            sendResponse(conn, status: 200, reason: "OK", contentType: "application/json", body: replyData)
        } catch {
            let replyObj: [String: Any] = ["ok": false, "error": error.localizedDescription]
            let replyData = (try? JSONSerialization.data(withJSONObject: replyObj)) ?? Data("{\"ok\":false}".utf8)
            sendResponse(conn, status: 400, reason: "Bad Request", contentType: "application/json", body: replyData)
        }
    }

    private func handleListLuts(_ conn: NWConnection) {
        let entries = lutProvider()
        var seen = Set<String>()
        var items: [[String: Any]] = []
        let fm = FileManager.default
        for entry in entries {
            let fileName = entry.url.lastPathComponent
            guard Self.isSafeCubeFileName(fileName) else { continue }
            let key = fileName.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            let size = (try? fm.attributesOfItem(atPath: entry.url.path)[.size] as? Int) ?? 0
            guard size <= Self.maxLutBytes else { continue }
            items.append([
                "name": entry.name,
                "file_name": fileName,
                "size_bytes": size,
            ])
        }
        let payload = (try? JSONSerialization.data(withJSONObject: ["luts": items])) ?? Data("{\"luts\":[]}".utf8)
        sendResponse(conn, status: 200, reason: "OK", contentType: "application/json", body: payload)
    }

    private func handleGetLut(_ conn: NWConnection, fileName: String) {
        guard Self.isSafeCubeFileName(fileName) else {
            sendResponse(conn, status: 400, reason: "Bad Request", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Invalid LUT filename\"}".utf8))
            return
        }
        let target = fileName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let entry = lutProvider().first(where: { $0.url.lastPathComponent.lowercased() == target }) else {
            sendResponse(conn, status: 404, reason: "Not Found", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"LUT not found\"}".utf8))
            return
        }
        do {
            let attrs = try FileManager.default.attributesOfItem(atPath: entry.url.path)
            let size = (attrs[.size] as? Int) ?? 0
            guard size <= Self.maxLutBytes else {
                sendResponse(conn, status: 413, reason: "Payload Too Large", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"LUT exceeds 8 MB\"}".utf8))
                return
            }
            let bytes = try Data(contentsOf: entry.url)
            sendResponse(conn, status: 200, reason: "OK", contentType: "text/plain; charset=utf-8", body: bytes)
        } catch {
            sendResponse(conn, status: 500, reason: "Internal Server Error", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Could not read LUT\"}".utf8))
        }
    }

    private func handleGetReference(_ conn: NWConnection) {
        referencePNGProvider { [weak self] data in
            guard let self else { conn.cancel(); return }
            self.queue.async {
                guard let data, !data.isEmpty else {
                    self.sendResponse(conn, status: 404, reason: "Not Found", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"No frame loaded\"}".utf8))
                    return
                }
                guard data.count <= Self.maxReferenceBytes else {
                    self.sendResponse(conn, status: 413, reason: "Payload Too Large", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"Reference exceeds 20 MB\"}".utf8))
                    return
                }
                self.sendResponse(conn, status: 200, reason: "OK", contentType: "image/png", body: data)
            }
        }
    }

    private func sendResponse(_ conn: NWConnection, status: Int, reason: String, contentType: String, body: Data) {
        let head = "HTTP/1.1 \(status) \(reason)\r\n"
            + "Content-Type: \(contentType)\r\n"
            + "Content-Length: \(body.count)\r\n"
            + "Connection: close\r\n\r\n"
        var payload = Data(head.utf8)
        payload.append(body)
        conn.send(content: payload, completion: .contentProcessed { _ in
            conn.cancel()
        })
    }

    private static func timestampSlug() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd_HHmmss"
        return f.string(from: Date())
    }
}
