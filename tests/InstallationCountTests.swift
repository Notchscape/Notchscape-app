import Foundation

final class Capture: URLProtocol, @unchecked Sendable {
    static let requests = OSAllocatedUnfairLock(initialState: [String]())
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        precondition(request.httpMethod == "POST" && request.url?.path == "/check-in")
        precondition(request.value(forHTTPHeaderField: "Authorization") == nil)
        precondition(request.value(forHTTPHeaderField: "Cookie") == nil)
        var data = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buf = [UInt8](repeating: 0, count: 64)
            let n = stream.read(&buf, maxLength: buf.count)
            data = Data(buf.prefix(n))
            stream.close()
        }
        let code = String(decoding: data, as: UTF8.self)
        precondition(code.count == 36 && UUID(uuidString: code) != nil)
        Self.requests.withLock { $0.append(code) }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 204,
                            httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
import os
@main struct InstallationCountTests {
    @MainActor static func main() async throws {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Capture.self]
        let address = "https://usage.invalid/check-in"
        for bad in ["", "http://usage.invalid/check-in", address + "?id=test"] {
            precondition(!InstallationCount(address: bad, defaults: defaults).available)
        }
        let app = InstallationCount(address: address, defaults: defaults, configuration: config)
        precondition(!app.enabled)
        app.start()
        await app.checkIn()
        precondition(Capture.requests.withLock { $0.isEmpty })
        app.setEnabled(true)
        try await Task.sleep(for: .milliseconds(250))
        let relaunch = InstallationCount(address: address, defaults: defaults, configuration: config)
        precondition(relaunch.enabled)
        await relaunch.checkIn()
        precondition(Capture.requests.withLock { $0.count == 1 })
        await relaunch.checkIn(now: Date().addingTimeInterval(86401))
        app.setEnabled(false)
        await app.checkIn()
        precondition(defaults.persistentDomain(forName: name)?.isEmpty != false)
        app.setEnabled(true)
        try await Task.sleep(for: .milliseconds(250))
        app.setEnabled(false)
        let ids = Capture.requests.withLock { $0 }
        precondition(ids.count == 3 && ids[0] == ids[1] && ids[2] != ids[0])
        print("PASS local consent, request shape, relaunch, daily limit, opt-out and ID rotation")
    }
}
