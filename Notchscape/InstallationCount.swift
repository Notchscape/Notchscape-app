import Foundation
import Combine

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}

/// Local consent and random token deliberately live outside account sync.
@MainActor
final class InstallationCount: ObservableObject {
    static let shared = InstallationCount(
        address: Bundle.main.object(forInfoDictionaryKey: "UsageCountEndpoint") as? String
    )
    private static let key = "localUsageCountConsentV1"
    private struct Consent: Codable {
        let id: UUID
        var sent: Date?
    }
    private let defaults: UserDefaults
    private let endpoint: URL?
    private let session: URLSession
    private var loop: Task<Void, Never>?
    @Published private(set) var enabled: Bool
    var available: Bool { endpoint != nil }

    init(address: String?, defaults: UserDefaults = .standard,
         configuration: URLSessionConfiguration = .ephemeral) {
        self.defaults = defaults
        let url = address.flatMap(URL.init(string:))
        if let url, url.scheme == "https", url.host != nil, url.user == nil,
           url.password == nil, url.query == nil, url.fragment == nil, url.path == "/check-in" {
            endpoint = url
        } else {
            endpoint = nil
        }
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForResource = 15
        session = URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
        enabled = Self.saved(in: defaults) != nil
    }

    private static func saved(in defaults: UserDefaults) -> Consent? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Consent.self, from: data)
    }

    func setEnabled(_ value: Bool) {
        guard enabled != value else { return }
        if value {
            guard available, let data = try? JSONEncoder().encode(Consent(id: UUID())) else { return }
            defaults.set(data, forKey: Self.key)
            enabled = true
            start()
        } else {
            loop?.cancel()
            loop = nil
            defaults.removeObject(forKey: Self.key)
            enabled = false
        }
    }

    func start() {
        guard enabled, available, loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled, self != nil {
                await self?.checkIn()
                try? await Task.sleep(for: .seconds(3600), tolerance: .seconds(60))
            }
        }
    }

    func checkIn(now: Date = Date()) async {
        guard enabled, let endpoint, var consent = Self.saved(in: defaults) else { return }
        if let sent = consent.sent, now.timeIntervalSince(sent) < 86400 { return }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("text/plain", forHTTPHeaderField: "Content-Type")
        request.setValue("Notchscape", forHTTPHeaderField: "User-Agent")
        request.setValue("*", forHTTPHeaderField: "Accept-Language")
        request.httpBody = Data(consent.id.uuidString.lowercased().utf8)
        guard let (_, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 204, !Task.isCancelled,
              Self.saved(in: defaults)?.id == consent.id else { return }
        consent.sent = now
        defaults.set(try? JSONEncoder().encode(consent), forKey: Self.key)
    }
}
