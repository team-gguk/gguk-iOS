import XCTest
import SwiftUI
@testable import DesignSystem

final class MHSocialLoginButtonSnapshotTests: XCTestCase {
    @MainActor
    func testAllProvidersRender() throws {
        let content = VStack(spacing: 8) {
            ForEach(MHSocialLoginProvider.allCases) { provider in
                MHSocialLoginButton(provider) {}
            }
        }
        .padding(20)
        .frame(width: 375)
        .background(Color.white)

        let renderer = ImageRenderer(content: content)
        renderer.scale = RenderScale.ink
        let image = try XCTUnwrap(renderer.uiImage)
        let expectedHeight: CGFloat = 212
        XCTAssertEqual(image.size.height, expectedHeight, accuracy: 0.5)

        if let dir = ProcessInfo.processInfo.environment["SNAP_DIR"], let data = image.pngData() {
            try? data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("social_login_buttons.png"))
        }
    }

    func testGoogleLogoAssetResolves() {
        XCTAssertNotNil(UIImage(named: "logoGoogle", in: SemanticColorBundle.current, compatibleWith: nil))
    }

    func testProviderTitlesMatchFigma() {
        XCTAssertEqual(MHSocialLoginProvider.kakao.title, "카카오 로그인")
        XCTAssertEqual(MHSocialLoginProvider.apple.title, "Apple로 로그인")
        XCTAssertEqual(MHSocialLoginProvider.google.title, "Google로 로그인")
    }
}
