#if DEBUG
import Foundation
import Network

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum ConnectionReader {
    static func routes() -> AsyncStream<RouteObservation> {
        AsyncStream { stream in
            #if targetEnvironment(simulator)
            stream.finish()
            #else
            let monitor = NWPathMonitor()
            stream.onTermination = { _ in monitor.cancel() }
            monitor.pathUpdateHandler = { path in
                stream.yield(RouteObservation(satisfied: path.status == .satisfied,
                                              wifi: path.usesInterfaceType(.wifi),
                                              cellular: path.usesInterfaceType(.cellular)))
            }
            monitor.start(queue: DispatchQueue(label: "iMetrics.route"))
            #endif
        }
    }

    // Debug operators supply their own controlled 204 endpoint. No third-party fallback.
    static func endpoint(_ text: String?) -> URL? {
        guard let text, let url = URL(string: text), url.scheme == "https",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil else { return nil }
        return url
    }

    static func probe(_ kind: ConnectionKind, url: URL) async throws -> ConnectionEvidence {
        #if targetEnvironment(simulator)
        return .inconclusive
        #else
        guard endpoint(url.absoluteString) == url else { return .inconclusive }
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.allowsCellularAccess = kind == .cellular
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 8
        let session = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpMethod = "HEAD"
        do {
            try Task.checkCancellation()
            let (_, response) = try await session.data(for: request)
            try Task.checkCancellation()
            return (response as? HTTPURLResponse)?.statusCode == 204 ? .response : .inconclusive
        } catch {
            try Task.checkCancellation()
            return (error as? URLError)?.code == .timedOut ? .timeout : .inconclusive
        }
        #endif
    }
}
#endif
