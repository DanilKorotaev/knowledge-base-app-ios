import Foundation

extension URLSessionKnowledgeBaseAPIClient {
    func registerDevice(
        token: String,
        apnsEnvironment: String,
        appVersion: String?
    ) async throws {
        let url = baseURL.appendingPathComponent("api")
            .appendingPathComponent("devices")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        struct Body: Encodable {
            let device_token: String
            let platform: String
            let apns_environment: String
            let app_version: String?
        }

        request.httpBody = try JSONEncoder().encode(
            Body(
                device_token: token,
                platform: "ios",
                apns_environment: apnsEnvironment,
                app_version: appVersion
            )
        )
        _ = try await performData(request)
    }

    func unregisterDevice(token: String) async throws {
        let encoded = token.addingPercentEncoding(
            withAllowedCharacters: .urlPathAllowed
        ) ?? token
        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("devices")
            .appendingPathComponent(encoded)
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        _ = try await performData(request)
    }
}
