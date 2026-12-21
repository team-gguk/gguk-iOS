import Foundation

/// 본앱과 공유 익스텐션이 함께 여는 Keychain 그룹.
///
/// 익스텐션은 번들 ID 가 달라(`…teamMino` vs `…teamMino.share-extension`) 기본 access group 이
/// 서로 다르다. Firebase Auth 가 세션을 Keychain 에 두므로, 이 그룹을 지정하지 않으면 익스텐션의
/// `currentUser` 가 **본앱에서 멀쩡히 로그인돼 있어도 nil** 이다.
///
/// 그룹 이름 앞의 팀 접두사는 **서명한 팀이 정한다.** entitlements 는 빌드가
/// `$(AppIdentifierPrefix)` 를 치환해 주지만 코드의 문자열은 그러지 않아서, 팀 ID 를 여기 적어 두면
/// 다른 팀으로 서명한 빌드(팀 이전, Xcode Cloud, 개인 팀)에서 이 값만 조용히 어긋난다 — 크래시가
/// 아니라 "세션이 안 보인다"로만 드러난다. 그래서 `Info.plist` 에 같은 빌드 설정을 실어 두고
/// (`AppIdentifierPrefix` 키) 실행 시점에 읽는다.
///
/// > ⚠️ 이 그룹을 쓰는 타깃(App, ShareExtension)의 `Info.plist` 에 `AppIdentifierPrefix` 키가
/// > 있어야 한다. 키가 없으면 접두사 없는 이름이 되어 Keychain 이 접근을 거부한다.
public enum SharedKeychain {
    /// 팀 접두사 뒤에 오는 부분. `App.entitlements`·`ShareExtension.entitlements` 의
    /// `$(AppIdentifierPrefix)` 뒤 문자열과 글자 그대로 같아야 한다.
    static let groupName = "com.mashup.teamMino.shared"

    static let prefixInfoKey = "AppIdentifierPrefix"

    public static let accessGroup = accessGroup(infoDictionary: Bundle.main.infoDictionary)

    static func accessGroup(infoDictionary: [String: Any]?) -> String {
        let prefix = infoDictionary?[prefixInfoKey] as? String ?? ""
        return prefix + groupName
    }
}
