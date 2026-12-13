import Domain
import Foundation

struct LinkedIdentityDTO: Decodable {
    let provider: String
    let linkedAt: Date

    func toDomain() -> LinkedIdentity? {
        SocialProvider(rawValue: provider).map { LinkedIdentity(provider: $0, linkedAt: linkedAt) }
    }
}
