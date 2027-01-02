import LoginSheetUI
import SwiftUI
import UIKit

/// 로그인 시트를 앱 창 위의 별도 창에 띄운다. 이유는 `inviteJoinGateSheet(_:purpose:)` 참조.
struct InviteJoinGateWindowModifier: ViewModifier {
    let store: InviteJoinGateStore?
    let purpose: InviteJoinGatePurpose
    @State private var presenter = InviteJoinGateWindowPresenter()

    func body(content: Content) -> some View {
        content
            .background(InviteJoinGateSceneAnchor(presenter: presenter))
            // 게이트가 통째로 사라져도(세션 종료) 거짓이 되어 시트를 걷는다.
            .onChange(of: store?.state.isLoginSheetPresented ?? false) { _, isPresented in
                if isPresented, let store {
                    presenter.present(store, purpose: purpose)
                } else {
                    presenter.dismiss()
                }
            }
    }
}

/// 로그인 시트 전용 창의 수명을 쥔다.
@Observable
@MainActor
final class InviteJoinGateWindowPresenter {
    private(set) var isPresented = false
    private(set) var store: InviteJoinGateStore?
    private(set) var purpose: InviteJoinGatePurpose = .joinInvite

    /// 앱 창 안에 놓인 뷰. 창을 띄울 scene 을 여기서 얻는다 — 이 패키지는 공유 익스텐션에도 링크돼
    /// `UIApplication.shared` 를 쓸 수 없다.
    @ObservationIgnored weak var anchor: UIView?
    @ObservationIgnored private var window: UIWindow?
    @ObservationIgnored private var didSheetAppear = false

    func present(_ store: InviteJoinGateStore, purpose: InviteJoinGatePurpose) {
        self.store = store
        self.purpose = purpose
        if window != nil {   // 닫히는 중에 다시 요청이 왔다
            isPresented = true
            return
        }
        guard let scene = anchor?.window?.windowScene else {
            // 띄울 곳이 없다. 게이트를 닫아 두지 않으면 떠 있는 줄 알고 다음 요청을 막는다.
            store.send(.dismissLoginSheet)
            return
        }
        anchor?.window?.endEditing(true)
        didSheetAppear = false
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        let host = UIHostingController(rootView: InviteJoinGateWindowRoot(presenter: self))
        host.view.backgroundColor = .clear
        window.rootViewController = host
        self.window = window
        // 소셜 로그인 화면은 key window 위에 뜬다 — 앱 창에 남겨 두면 로그인 시트 뒤로 들어간다.
        window.makeKeyAndVisible()
    }

    func dismiss() {
        isPresented = false
        // 시트가 뜨기 전이면 닫힘 콜백이 오지 않는다 — 투명한 창이 남아 앱의 터치를 막지 않게 바로 걷는다.
        if !didSheetAppear { removeWindow() }
    }

    func rootDidAppear() { isPresented = true }
    func sheetDidAppear() { didSheetAppear = true }

    /// 사용자가 시트를 끌어내리거나 바깥을 눌러 닫았다.
    ///
    /// 표시 여부를 여기서 바로 내린다. 게이트 상태가 바뀌어 ``dismiss()`` 로 돌아오기를 기다리면 그보다 먼저
    /// ``sheetDidDismiss()`` 가 불려, 창을 걷지 못하고 투명한 창이 앱의 터치를 막는다.
    func userDidDismiss() {
        isPresented = false
        store?.send(.dismissLoginSheet)
    }

    func sheetDidDismiss() {
        didSheetAppear = false
        guard !isPresented else { return }
        removeWindow()
    }

    private func removeWindow() {
        guard let window else { return }
        window.isHidden = true
        window.rootViewController = nil
        self.window = nil
        store = nil
        anchor?.window?.makeKey()
    }
}

private struct InviteJoinGateWindowRoot: View {
    let presenter: InviteJoinGateWindowPresenter

    var body: some View {
        Color.clear
            .onAppear { presenter.rootDidAppear() }
            .sheet(isPresented: Binding(
                get: { presenter.isPresented },
                set: { if !$0 { presenter.userDidDismiss() } }
            ), onDismiss: presenter.sheetDidDismiss) {
                let store = presenter.store
                SignInGateSheetContent(
                    copy: presenter.purpose.copy,
                    isSigningIn: store?.state.isSigningIn ?? false,
                    isFailureVisible: store?.state.notice == .signInFailed,
                    onSelect: { store?.send(.selectLoginProvider($0)) },
                    onDismiss: { store?.send(.dismissLoginSheet) },
                    onFailureExpired: { store?.send(.dismissNotice) }
                )
                .onAppear { presenter.sheetDidAppear() }
            }
    }
}

private struct InviteJoinGateSceneAnchor: UIViewRepresentable {
    let presenter: InviteJoinGateWindowPresenter

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        presenter.anchor = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}
