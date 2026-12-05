import Foundation

struct AuthUserDTO: Codable, Equatable, Sendable {
    let id: Int
    let login: String
    let email: String?
    let role: String?
    let mustChangePassword: Bool
    let cursorIsolation: String?
    let vaultRootRelative: String?
    let nextcloudUsername: String?
    let kbFolder: String?
    let hasNcAppPassword: Bool?

    enum CodingKeys: String, CodingKey {
        case id, login, email, role
        case mustChangePassword = "must_change_password"
        case cursorIsolation = "cursor_isolation"
        case vaultRootRelative = "vault_root_relative"
        case nextcloudUsername = "nextcloud_username"
        case kbFolder = "kb_folder"
        case hasNcAppPassword = "has_nc_app_password"
    }
}

struct AuthNcFolderDTO: Codable, Equatable, Sendable, Identifiable {
    let path: String
    let name: String

    var id: String { path }
}

struct AuthNcFoldersResponse: Codable, Equatable, Sendable {
    let current: String
    let browsePath: String
    let parentPath: String?
    let hasNcAppPassword: Bool
    let folders: [AuthNcFolderDTO]

    enum CodingKeys: String, CodingKey {
        case current
        case browsePath = "browse_path"
        case parentPath = "parent_path"
        case hasNcAppPassword = "has_nc_app_password"
        case folders
    }

    init(
        current: String,
        browsePath: String = "/",
        parentPath: String? = nil,
        hasNcAppPassword: Bool,
        folders: [AuthNcFolderDTO]
    ) {
        self.current = current
        self.browsePath = browsePath
        self.parentPath = parentPath
        self.hasNcAppPassword = hasNcAppPassword
        self.folders = folders
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        current = try container.decode(String.self, forKey: .current)
        browsePath = try container
            .decodeIfPresent(String.self, forKey: .browsePath) ?? "/"
        parentPath = try container.decodeIfPresent(
            String.self,
            forKey: .parentPath
        )
        hasNcAppPassword = try container.decode(
            Bool.self,
            forKey: .hasNcAppPassword
        )
        folders = try container.decode([AuthNcFolderDTO].self, forKey: .folders)
    }
}

struct AuthTokenResponse: Codable, Equatable, Sendable {
    let accessToken: String
    let refreshToken: String
    let tokenType: String?
    let expiresIn: Int?
    let user: AuthUserDTO

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case user
    }
}

struct AuthSignupStatus: Codable, Equatable, Sendable {
    let openSignup: Bool
    /// True when this server can return the app from Telegram login.
    /// Missing on older servers, which means the button stays hidden.
    let telegramAppLogin: Bool

    enum CodingKeys: String, CodingKey {
        case openSignup = "open_signup"
        case telegramAppLogin = "telegram_app_login"
    }

    init(openSignup: Bool, telegramAppLogin: Bool = false) {
        self.openSignup = openSignup
        self.telegramAppLogin = telegramAppLogin
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        openSignup = try container.decode(Bool.self, forKey: .openSignup)
        telegramAppLogin = try container.decodeIfPresent(
            Bool.self,
            forKey: .telegramAppLogin
        ) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(openSignup, forKey: .openSignup)
        try container.encode(telegramAppLogin, forKey: .telegramAppLogin)
    }
}

struct AuthMeResponse: Codable, Equatable, Sendable {
    let user: AuthUserDTO
}
