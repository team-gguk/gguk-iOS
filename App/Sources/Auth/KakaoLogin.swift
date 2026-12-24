import Foundation
import KakaoSDKAuth
import KakaoSDKCommon
import Logging

/// 카카오 SDK 초기화와, 카카오톡에서 돌아온 URL 전달.
///
/// SDK 호출을 이 타입과 `KakaoCredentialProvider` 안에 가둔다 — 앱의 나머지는 KakaoSDK 를 import 하지 않는다.
@MainActor
enum KakaoLogin {
    /// SDK 초기화 여부. 앱 키가 없는 빌드(`Secrets.xcconfig` 미설정)에서는 false 로 남는다.
    private(set) static var isConfigured = false

    /// 카카오톡에서 로그인 결과 URL 이 도착했을 때 불린다.
    /// `KakaoCredentialProvider` 가 "응답 없이 돌아옴" 감시를 푸는 데 쓴다.
    static var redirectDidArrive: (() -> Void)?

    /// 앱 시작 시 1회 호출한다. 키가 비어 있으면 초기화를 건너뛴다 — 카카오 로그인만
    /// `providerUnavailable` 로 실패하고 나머지는 그대로 동작한다.
    static func configure() {
        let appKey = Bundle.main.object(forInfoDictionaryKey: "KakaoNativeAppKey") as? String ?? ""
        guard !appKey.isEmpty else {
            Log.warning("카카오 네이티브 앱 키 미설정 — 카카오 로그인을 쓸 수 없다 (App/Config/Secrets.xcconfig)")
            return
        }
        KakaoSDK.initSDK(appKey: appKey)
        isConfigured = true
    }

    /// 카카오 로그인 결과 URL 이면 SDK 에 넘기고 true 를 돌려준다. 그 밖의 URL 은 건드리지 않는다.
    ///
    /// ⚠️ `isConfigured` 가드를 빼면 안 된다. `AuthApi.isKakaoTalkLoginUrl` 은 초기화 전에 부르면
    ///    SDK 안에서 크래시한다(`redirectUri()` 의 `try!`) — 키 없는 빌드에서 초대 링크를 열 때마다 죽는다.
    static func handle(_ url: URL) -> Bool {
        guard isConfigured, AuthApi.isKakaoTalkLoginUrl(url) else { return false }
        redirectDidArrive?()
        if !AuthController.handleOpenUrl(url: url) {
            // 기다리던 로그인이 없다 — 카카오톡에 있는 동안 앱이 종료됐다가 이 URL 로 다시 켜진 경우.
            // SDK 가 들고 있던 요청 정보가 사라져 이어 갈 수 없고, 사용자는 다시 로그인해야 한다.
            Log.warning("받을 곳이 없는 카카오 로그인 결과 URL 을 버린다")
        }
        return true
    }
}
