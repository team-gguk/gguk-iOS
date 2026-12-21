import Domain

/// 비회원에게 로그인을 요구하는 진입 게이트가 묻는 "지금 회원인가" 의 답.
///
/// **확인하지 못한 것(`unavailable`)을 비회원(`guest`)과 가른다.** 프로필 조회가 네트워크로 실패했는데
/// 비회원으로 치면, 이미 로그인한 사용자에게 로그인 시트를 띄우게 된다.
public enum SignInStatus: Equatable, Sendable {
    case signedIn
    case guest
    /// 프로필을 읽지 못해 판단할 수 없다(네트워크·서버 실패). 시트를 띄우지 않고 오류만 알린다.
    case unavailable
}

/// 로그인 시트에서 소셜 로그인을 시도한 결과.
public enum SignInResult: Equatable, Sendable {
    case signedIn
    /// 사용자가 소셜 로그인 화면을 닫았다. 실패가 아니라 안내 없이 시트에 머문다.
    case cancelled
    case failed
}

/// 로그인이 필요한 진입(공동방 만들기·초대 합류)이 함께 쓰는 회원 확인 + 소셜 로그인.
///
/// 상태를 들지 않는다 — 시트 표시·진행 중 여부는 이 게이트를 쓰는 화면의 Store 가 든다.
public struct SignInGate: Sendable {
    private let fetchProfile: FetchProfileUseCase
    private let socialSignIn: SocialSignInUseCase

    public init(fetchProfile: FetchProfileUseCase, signIn: SocialSignInUseCase) {
        self.fetchProfile = fetchProfile
        self.socialSignIn = signIn
    }

    /// 지금 회원인가. 취소(`CancellationError`)는 결과가 아니므로 그대로 던진다.
    ///
    /// `guest` 는 **프로필을 실제로 읽었고 그 프로필이 비회원일 때만** 나온다. 그 밖의 실패는 모두
    /// `unavailable` 이다.
    public func status() async throws -> SignInStatus {
        do {
            let profile = try await fetchProfile.execute()
            return profile.isGuest ? .guest : .signedIn
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return .unavailable
        }
    }

    public func signIn(with provider: SocialProvider) async -> SignInResult {
        do {
            _ = try await socialSignIn.execute(provider: provider)
            return .signedIn
        } catch is CancellationError {
            return .cancelled
        } catch DomainError.signInCancelled {
            return .cancelled
        } catch {
            return .failed
        }
    }
}
