import Foundation

public protocol RestoreSessionUseCase: Sendable {
    func execute() async throws -> Bool
}

public protocol StartGuestSessionUseCase: Sendable {
    func execute() async throws
}

public struct DefaultRestoreSessionUseCase: RestoreSessionUseCase {
    private let session: AuthSessionRepository

    public init(session: AuthSessionRepository) {
        self.session = session
    }

    public func execute() async throws -> Bool {
        try await session.restoreSession()
    }
}

public struct DefaultStartGuestSessionUseCase: StartGuestSessionUseCase {
    private let session: AuthSessionRepository

    public init(session: AuthSessionRepository) {
        self.session = session
    }

    public func execute() async throws {
        guard await !session.hasSession() else { return }
        try await session.startGuest()
    }
}
