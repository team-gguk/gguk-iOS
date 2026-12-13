import XCTest
@testable import DesignSystem

final class MHTextButtonSizeTests: XCTestCase {
    func testSizeTypographyMatchesFigma() {
        XCTAssertEqual(MHTextButtonSize.body1.typography, .body1NormalBold)
        XCTAssertEqual(MHTextButtonSize.body2.typography, .body2NormalBold)
    }
}
