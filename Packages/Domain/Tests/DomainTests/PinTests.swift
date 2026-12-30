import Foundation
import Testing
@testable import Domain

private let registrant = MemberProfile(id: MemberID("u1"), nickname: "등록자", avatarColor: nil)

private func pin(createdBy: MemberProfile?) -> Pin {
    PinFixture.pin(createdAt: Date(timeIntervalSince1970: 0), createdBy: createdBy)
}

struct PinRegistrationTests {
    @Test("등록한 사람만 자기 장소로 본다")
    func registeredByRegistrant() {
        #expect(pin(createdBy: registrant).isRegistered(by: registrant.id))
        #expect(!pin(createdBy: registrant).isRegistered(by: MemberID("u9")))
    }

    @Test("내 신원이나 등록자를 모르면 내 장소가 아니다 — 둘 다 몰라도 마찬가지다")
    func rejectsUnknown() {
        #expect(!pin(createdBy: registrant).isRegistered(by: nil))
        #expect(!pin(createdBy: nil).isRegistered(by: registrant.id))
        #expect(!pin(createdBy: nil).isRegistered(by: nil))
    }
}
