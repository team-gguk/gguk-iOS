import XCTest
import SwiftUI
import DesignSystem
@testable import LoginSheetUI

final class LoginSheetViewSnapshotTests: XCTestCase {
    @MainActor
    func testSharedRoomGateApple() throws {
        try snap("login_sheet_shared_room_apple", copy: .sharedRoomGate, providers: [.kakao, .apple])
    }

    @MainActor
    func testSharedRoomGateGoogle() throws {
        try snap("login_sheet_shared_room_google", copy: .sharedRoomGate, providers: [.kakao, .google])
    }

    @MainActor
    func testSignInOrSignUp() throws {
        try snap("login_sheet_sign_in", copy: .signInOrSignUp, providers: [.kakao, .apple])
    }

    @MainActor
    func testAddLoginMethod() throws {
        try snap("login_sheet_add_method", copy: .addLoginMethod, providers: [.kakao, .google])
    }

    @MainActor
    func testWithoutDismissButton() throws {
        let copy = LoginSheetCopy(title: "제목", message: "설명", dismissTitle: nil)
        try snap("login_sheet_no_dismiss", copy: copy, providers: MHSocialLoginProvider.allCases)
    }

    func testPresetCopyMatchesFigma() {
        XCTAssertEqual(LoginSheetCopy.sharedRoomGate.dismissTitle, "나중에 할게요")
        XCTAssertEqual(LoginSheetCopy.signInOrSignUp.title, "로그인 또는 회원가입")
        XCTAssertEqual(LoginSheetCopy.addLoginMethod.dismissTitle, "취소")
        XCTAssertEqual(LoginSheetCopy.sharedRoomGate.messageTypography, .body1NormalMedium)
        XCTAssertEqual(LoginSheetCopy.signInOrSignUp.messageTypography, .body2NormalMedium)
        XCTAssertEqual(LoginSheetCopy.addLoginMethod.messageTypography, .body1NormalMedium)
    }

    @MainActor
    private func snap(_ name: String, copy: LoginSheetCopy, providers: [MHSocialLoginProvider]) throws {
        let content = LoginSheetView(copy: copy, providers: providers, onSelect: { _ in })
            .padding(.bottom, 34)
            .background(Color.white)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20))
            .frame(width: 375)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        let image = try XCTUnwrap(renderer.uiImage)
        XCTAssertEqual(image.size.width, 375, accuracy: 0.5)
        if let dir = ProcessInfo.processInfo.environment["SNAP_DIR"], let data = image.pngData() {
            try? data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        }
    }
}
