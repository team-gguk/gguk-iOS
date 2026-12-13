public enum SignInProvider: Equatable, Sendable, CaseIterable {
    case kakao
    case apple
    case google
}

public enum SignInOutcome: Equatable, Sendable {
    case newMember
    case existingMember
}

public protocol SignInUseCase: Sendable {
    func execute(provider: SignInProvider) async throws -> SignInOutcome
}
