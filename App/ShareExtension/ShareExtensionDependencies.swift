import Core
import Data
import Domain
import Foundation
import Networking
import SavePostUI
import ShareExtensionUI

/// 익스텐션의 Composition Root. 본앱 `AppDependencies` 와 같은 역할이되 익스텐션이 쓰는 것만 조립한다
/// — 별도 프로세스라 본앱이 만든 그래프를 물려받을 수 없고, 네트워크 호출도 여기서 직접 나간다.
struct ShareExtensionDependencies {
    private let fetchRooms: FetchRoomsUseCase
    private let saveLink: SaveLinkToRoomsUseCase
    private let fetchProfile: FetchProfileUseCase

    init() {
        let tokenStore = KeychainAuthTokenStore(accessGroup: SharedKeychain.accessGroup)
        let authClient = URLSessionHTTPClient(baseURL: APIEnvironment.baseURL)
        let tokenRefresher = AuthTokenRefresher(store: tokenStore, refreshClient: authClient)
        let client = URLSessionHTTPClient(
            baseURL: APIEnvironment.baseURL,
            tokenProvider: LegacyFallbackAuthTokenProvider(primary: tokenRefresher, legacy: FirebaseLegacyTokenReader())
        )
        self.fetchRooms = DefaultFetchRoomsUseCase(repository: RoomRepositoryImpl(client: client))
        self.saveLink = DefaultSaveLinkToRoomsUseCase(repository: SaveLinkRepositoryImpl(client: client))
        self.fetchProfile = DefaultFetchProfileUseCase(
            repository: ProfileRepositoryImpl(client: client),
            cache: InMemoryLastKnownProfileRepository()
        )
    }

    func makeSaveLinkDependencies() -> SaveLinkDependencies {
        SaveLinkDependencies(
            loadRooms: {
                async let rooms = fetchRooms.execute()
                // 프로필을 못 읽었으면 비회원으로 치지 않는다 — 회원에게 공동방이 잠긴 것처럼 보이게 된다.
                async let profile = try? fetchProfile.execute()
                let isGuest = await profile?.isGuest ?? false
                return try await rooms.map { SavePostRoom($0, isGuest: isGuest) }
            },
            save: { url, roomIDs in try await saveLink.execute(url: url, roomIDs: roomIDs) },
            // 완료 스낵바를 읽을 시간. 이만큼 지나면 익스텐션이 스스로 닫힌다.
            holdCompletion: { try? await Task.sleep(for: .seconds(1.2)) }
        )
    }
}
