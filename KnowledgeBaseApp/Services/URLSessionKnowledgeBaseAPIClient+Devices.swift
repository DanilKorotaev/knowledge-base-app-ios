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
            let deviceToken: String
            let platform: String
            let apnsEnvironment: String
            let appVersion: String?

            enum CodingKeys: String, CodingKey {
                case deviceToken = "device_token"
                case platform
                case apnsEnvironment = "apns_environment"
                case appVersion = "app_version"
            }
        }

        request.httpBody = try JSONEncoder().encode(
            Body(
                deviceToken: token,
                platform: "ios",
                apnsEnvironment: apnsEnvironment,
                appVersion: appVersion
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
