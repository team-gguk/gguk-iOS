import Networking

enum AccountAPI {
    private static let base = "api/v1/users/me"

    static func link(_ body: SocialCredentialRequestDTO) -> Endpoint<LinkedIdentityDTO> {
        Endpoint(path: "\(base)/identities", method: .post, body: .json(body))
    }

    static func unlink(provider: String) -> Endpoint<OkResponse> {
        Endpoint(path: "\(base)/identities/\(provider)", method: .delete)
    }

    static func withdraw() -> Endpoint<OkResponse> {
        Endpoint(path: base, method: .delete)
    }
}
