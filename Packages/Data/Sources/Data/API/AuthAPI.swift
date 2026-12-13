import Networking

enum AuthAPI {
    private static let base = "api/v1/auth"

    static func guest(bearer: String?) -> Endpoint<AuthTokenPairDTO> {
        Endpoint(path: "\(base)/guest", method: .post, headers: authorization(bearer), auth: .none)
    }

    static func login(_ body: SocialCredentialRequestDTO, bearer: String?) -> Endpoint<AuthTokenPairDTO> {
        Endpoint(path: "\(base)/login", method: .post, headers: authorization(bearer), body: .json(body), auth: .none)
    }

    static func refresh(_ body: RefreshRequestDTO) -> Endpoint<AuthTokenPairDTO> {
        Endpoint(path: "\(base)/refresh", method: .post, body: .json(body), auth: .none)
    }

    static func logout(bearer: String) -> Endpoint<OkResponse> {
        Endpoint(path: "\(base)/logout", method: .post, headers: authorization(bearer), auth: .unregisteredUser)
    }

    private static func authorization(_ bearer: String?) -> [String: String] {
        guard let bearer else { return [:] }
        return ["Authorization": "Bearer \(bearer)"]
    }
}
