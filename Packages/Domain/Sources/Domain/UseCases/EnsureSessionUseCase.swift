import Foundation

public protocol EnsureSessionUseCase: Sendable {
    func execute() async throws
}

public struct DefaultEnsureSessionUseCase: EnsureSessionUseCase {
    private let session: AuthSessionRepository

    public init(session: AuthSessionRepository) {
        self.session = session
    }

    public func execute() async throws {
        guard await !session.hasSession() else { return }
        try await session.startGuest()
    }
}
