import Foundation
@testable import KnowledgeBaseApp
import XCTest

extension KnowledgeBaseAPIClientTests {
    func makeClient(
        config: URLSessionConfiguration,
        authToken: String? = "tok"
    ) -> URLSessionKnowledgeBaseAPIClient {
        let base = URL(string: "https://kb.test")!
        return URLSessionKnowledgeBaseAPIClient(
            baseURL: base,
            authToken: authToken,
            urlSession: URLSession(configuration: config)
        )
    }
}

final class MockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var requestHandler:
        ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest)
        -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(
                self,
                didFailWithError: URLError(.badURL)
            )
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(
                self,
                didReceive: response,
                cacheStoragePolicy: .notAllowed
            )
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
