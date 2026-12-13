import Foundation
import Security

#if DEBUG
    import CryptoKit
    struct LabConfig: Decodable, Sendable {
        let origin, pin, token: String
        static func parse(_ raw: String?) -> LabConfig? {
            guard let raw, let config = try? JSONDecoder().decode(Self.self, from: Data(raw.utf8)),
                let url = URL(string: config.origin), url.scheme == "https", let host = url.host,
                let port = url.port,
                config.origin == "https://\(host):\(port)", (1024...65535).contains(port),
                config.token.wholeMatch(of: /[A-Za-z0-9_-]{64}/) != nil,
                Data(base64Encoded: config.pin)?.count == 32
            else { return nil }
            let octets = host.split(separator: ".").compactMap { UInt8($0) }
            guard octets.count == 4, octets.map(String.init).joined(separator: ".") == host,
                octets[0] == 10 || (octets[0] == 192 && octets[1] == 168)
                    || (octets[0] == 172 && (16...31).contains(octets[1]))
            else { return nil }
            return config
        }
    }
    private final class LabDelegate: NSObject, URLSessionTaskDelegate {
        let config: LabConfig
        init(_ config: LabConfig) { self.config = config }
        func urlSession(
            _ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
            completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
        ) {
            let space = challenge.protectionSpace
            guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
                space.host == URL(string: config.origin)?.host, space.port == URL(string: config.origin)?.port,
                let trust = space.serverTrust,
                let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
                let cert = chain.first,
                Data(SHA256.hash(data: SecCertificateCopyData(cert) as Data)).base64EncodedString() == config.pin,
                SecTrustSetAnchorCertificates(trust, [cert] as CFArray) == errSecSuccess,
                SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess,
                SecTrustEvaluateWithError(trust, nil)
            else {
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            completionHandler(.useCredential, URLCredential(trust: trust))
        }
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }
#endif

struct Session: Codable, Sendable {
    let userId, email, name, accessToken, refreshToken: String
}
struct DeviceSession: Decodable, Identifiable {
    let id, deviceName, createdAt: String
    let current: Bool
}
struct Reply: Decodable { let reply: String }
struct Failure: LocalizedError, Sendable {
    let reason: String
    var status = 0
    var existingRecordId: String?
    var recordId: String?
    init(_ message: String, _ status: Int = 0) {
        reason = message
        self.status = status
    }
    var errorDescription: String? { reason }
}

enum Vault {
    // Keep local development sessions separate from each hosted API.
    static var sessionAccount: String {
        #if DEBUG
            if LabConfig.parse(ProcessInfo.processInfo.environment["LIVORA_LAB"]) != nil { return "session" }
        #endif
        guard let origin = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
            URL(string: origin)?.scheme == "https"
        else { return "session" }
        return "session@" + origin
    }
    static var address: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "livora",
            kSecAttrAccount as String: sessionAccount,
        ]
    }
    static func read() -> Session? {
        var query = address
        query[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(Session.self, from: data)
    }
    static func write(_ session: Session?) throws {
        guard let session else {
            let status = SecItemDelete(address as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw Failure("Couldn’t remove credentials.")
            }
            return
        }
        let values: [String: Any] = [
            kSecValueData as String: try JSONEncoder().encode(session),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        let result = SecItemUpdate(address as CFDictionary, values as CFDictionary)
        if result == errSecItemNotFound {
            guard SecItemAdd(address.merging(values) { $1 } as CFDictionary, nil) == errSecSuccess else {
                throw Failure("Keychain unavailable.")
            }
        } else if result != errSecSuccess {
            throw Failure("Unlock the device and try again.")
        }
    }
}

@MainActor @Observable final class API {
    private(set) var session: Session?
    private var renewing: Task<Session, Error>?
    private let transport: URLSession
    #if DEBUG
        private let lab: LabConfig?
        var labMode: Bool { lab != nil }
        func httpsReady() async -> Bool {
            guard URL(string: base)?.scheme == "https",
                let data = try? await request("health/ready", method: "GET", body: nil, token: nil)
            else { return false }
            return (try? JSONDecoder().decode([String: String].self, from: data))?["status"] == "ready"
        }
    #endif
    private let base: String
    private let persist: Bool
    init(base: String? = nil, persist: Bool = true) {
        let configured = base ?? Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String ?? ""
        #if DEBUG
            let config = base == nil ? LabConfig.parse(ProcessInfo.processInfo.environment["LIVORA_LAB"]) : nil
            self.lab = config
            self.base = config?.origin ?? configured
            transport = URLSession(
                configuration: .ephemeral, delegate: config.map(LabDelegate.init), delegateQueue: nil)
        #else
            self.base = configured
            transport = URLSession(configuration: .ephemeral)
        #endif
        self.persist = persist
        session = persist ? Vault.read() : nil
    }
    func set(_ new: Session?) throws {
        if persist { try Vault.write(new) }
        session = new
    }
    private func request(_ route: String, method: String, body: Data?, token: String?) async throws -> Data {
        guard let url = URL(string: base + "/api/v1/" + route), let host = url.host, !host.hasSuffix(".invalid"),
            url.scheme == "https" || (host == "localhost" && url.scheme == "http")
        else { throw Failure("Configure an HTTPS server for this build.") }
        var req = URLRequest(url: url, timeoutInterval: 18)
        #if DEBUG
            if let lab {
                guard url.absoluteString.hasPrefix(lab.origin + "/api/v1/") else {
                    throw Failure("Wrong development address.")
                }
                req.setValue(lab.token, forHTTPHeaderField: "X-Livora-Lab")
            }
            #if os(iOS) && !targetEnvironment(simulator)
                if lab == nil && host == "localhost" {
                    throw Failure(
                        "Start LIVORA from the Mac development launcher for sign-in. Your existing workspace is available offline."
                    )
                }
            #endif
        #endif
        req.httpMethod = method
        req.httpBody = body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        let (data, response) = try await transport.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(code) else {
            struct Problem: Decodable {
                let message: String
                let existingRecordId, recordId: String?
            }
            let detail = try? JSONDecoder().decode(Problem.self, from: data)
            var failure = Failure(detail?.message ?? "Request failed (\(code)). Try again.", code)
            failure.existingRecordId = detail?.existingRecordId
            failure.recordId = detail?.recordId
            throw failure
        }
        return data
    }
    func publicPost(_ route: String, _ values: [String: String]) async throws -> Data {
        var fields: [String: Any] = values
        if route == "register" { fields["termsAccepted"] = true }
        return try await request(
            "auth/" + route, method: "POST", body: JSONSerialization.data(withJSONObject: fields), token: nil)
    }
    private func refresh(_ old: Session) async throws -> Session {
        if let renewing { return try await renewing.value }
        let task = Task {
            let data = try await publicPost("refresh", ["refreshToken": old.refreshToken])
            let result = try JSONDecoder().decode(Session.self, from: data)
            guard session?.refreshToken == old.refreshToken, result.userId == old.userId else {
                throw CancellationError()
            }
            try set(result)
            return result
        }
        renewing = task
        defer { renewing = nil }
        return try await task.value
    }
    @discardableResult func send(_ route: String, _ method: String = "GET", _ body: Data? = nil) async throws
        -> Data
    {
        guard let initial = session else { throw Failure("Sign in to continue.", 401) }
        do {
            let data = try await request(route, method: method, body: body, token: initial.accessToken)
            guard session?.userId == initial.userId else { throw CancellationError() }
            return data
        } catch let failure as Failure where failure.status == 401 {
            guard var current = session, current.userId == initial.userId else { throw CancellationError() }
            if current.accessToken == initial.accessToken { current = try await refresh(initial) }
            let data = try await request(route, method: method, body: body, token: current.accessToken)
            guard session?.userId == initial.userId else { throw CancellationError() }
            return data
        }
    }
    func get<T: Decodable>(_ type: T.Type, _ route: String, _ method: String = "GET", _ body: Data? = nil)
        async throws -> T
    {
        try JSONDecoder().decode(type, from: await send(route, method, body))
    }
}
