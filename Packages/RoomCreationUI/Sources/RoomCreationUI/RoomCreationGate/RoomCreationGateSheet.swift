import SwiftUI

/// 공동방 로그인 시트의 내용(만들기·예전 공동방 열기). 다른 시트와 `.sheet(item:)` 하나를 나눠 쓰는 화면이 직접 넣는다.
public struct RoomCreationGateSheetContent: View {
    private let state: RoomCreationGateState
    private let send: (RoomCreationGateAction) -> Void

    public init(state: RoomCreationGateState, send: @escaping (RoomCreationGateAction) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        SignInGateSheetContent(
            copy: state.requestedRoomID == nil ? .sharedRoomGate : .existingSharedRoomGate,
            isSigningIn: state.isSigningIn,
            isFailureVisible: state.notice == .signInFailed,
            onSelect: { send(.selectLoginProvider($0)) },
            onDismiss: { send(.dismissLoginSheet) },
            onFailureExpired: { send(.dismissNotice) }
        )
    }
}

/// 회원 여부를 확인하지 못했다는 안내. 잠깐 떴다 스스로 사라진다. 자리는 붙이는 화면이 정한다.
public struct RoomCreationGateNetworkNotice: View {
    private let state: RoomCreationGateState
    private let send: (RoomCreationGateAction) -> Void

    public init(state: RoomCreationGateState, send: @escaping (RoomCreationGateAction) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        if state.notice == .networkUnavailable {
            SignInGateNoticeSnackbar(.networkUnavailable)
                .padding(.horizontal, 20)
                .allowsHitTesting(false)
                .transition(.opacity)
                .task {
                    do { try await Task.sleep(for: .seconds(3)) } catch { return }
                    send(.dismissNotice)
                }
        }
    }
}

public extension View {
    /// 공동방 로그인 시트를 붙인다.
    func roomCreationGateSheet(
        _ state: RoomCreationGateState,
        send: @escaping (RoomCreationGateAction) -> Void
    ) -> some View {
        sheet(isPresented: Binding(
            get: { state.isLoginSheetPresented },
            set: { if !$0 { send(.dismissLoginSheet) } }
        )) {
            RoomCreationGateSheetContent(state: state, send: send)
        }
    }
}
