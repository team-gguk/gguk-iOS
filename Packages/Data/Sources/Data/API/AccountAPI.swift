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
        // 재시도 금지: 서버가 계정을 지운 뒤 응답만 늦으면, 재시도가 401 을 받아 성공한 탈퇴를 실패로 보인다.
        Endpoint(path: base, method: .delete, isRetryable: false)
    }
}
