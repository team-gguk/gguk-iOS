import Testing
@testable import Core

@Suite("SharedKeychain 그룹 이름")
struct SharedKeychainTests {
    @Test("Info.plist 의 팀 접두사를 그룹 이름 앞에 붙인다")
    func prefixFromInfoDictionary() {
        let group = SharedKeychain.accessGroup(infoDictionary: ["AppIdentifierPrefix": "ABCDE12345."])
        #expect(group == "ABCDE12345.com.mashup.teamMino.shared")
    }

    @Test("서명 팀이 바뀌면 그룹 이름도 따라 바뀐다")
    func followsSigningTeam() {
        let first = SharedKeychain.accessGroup(infoDictionary: ["AppIdentifierPrefix": "AAAAAAAAAA."])
        let second = SharedKeychain.accessGroup(infoDictionary: ["AppIdentifierPrefix": "BBBBBBBBBB."])
        #expect(first != second)
    }

    @Test("키가 없으면 접두사 없이 그룹 이름만 돌려준다")
    func missingPrefix() {
        #expect(SharedKeychain.accessGroup(infoDictionary: nil) == "com.mashup.teamMino.shared")
        #expect(SharedKeychain.accessGroup(infoDictionary: [:]) == "com.mashup.teamMino.shared")
    }

    @Test("키 값이 문자열이 아니면 접두사로 쓰지 않는다")
    func nonStringPrefix() {
        #expect(SharedKeychain.accessGroup(infoDictionary: ["AppIdentifierPrefix": 1]) == "com.mashup.teamMino.shared")
    }
}
