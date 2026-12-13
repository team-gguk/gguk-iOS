import AuthenticationServices
import Domain
import UIKit

protocol SocialCredentialProviding: Sendable {
    func credential() async throws -> SocialCredential
}

@MainActor
final class AppleCredentialProvider: NSObject, SocialCredentialProviding {
    private var controller: ASAuthorizationController?
    private var continuation: CheckedContinuation<SocialCredential, Error>?

    override init() {
        super.init()
    }

    func credential() async throws -> SocialCredential {
        if let pending = continuation {
            continuation = nil
            pending.resume(throwing: DomainError.signInCancelled)
        }
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.requestedScopes = []
            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self
            self.controller = controller
            controller.performRequests()
        }
    }

    private func finish(_ result: Result<SocialCredential, Error>) {
        let pending = continuation
        continuation = nil
        controller = nil
        pending?.resume(with: result)
    }

    nonisolated private static func credential(from authorization: ASAuthorization) -> Result<SocialCredential, Error> {
        guard
            let apple = authorization.credential as? ASAuthorizationAppleIDCredential,
            let tokenData = apple.identityToken,
            let idToken = String(data: tokenData, encoding: .utf8),
            let codeData = apple.authorizationCode,
            let code = String(data: codeData, encoding: .utf8)
        else {
            return .failure(DomainError.invalidSocialToken)
        }
        return .success(.apple(idToken: idToken, authorizationCode: code))
    }

    nonisolated private static func domainError(from error: Error) -> DomainError {
        if let authError = error as? ASAuthorizationError, authError.code == .canceled {
            return .signInCancelled
        }
        return .providerUnavailable
    }
}

extension AppleCredentialProvider: ASAuthorizationControllerDelegate {
    nonisolated func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        let result = Self.credential(from: authorization)
        MainActor.assumeIsolated { finish(result) }
    }

    nonisolated func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithError error: Error
    ) {
        let mapped = Self.domainError(from: error)
        MainActor.assumeIsolated { finish(.failure(mapped)) }
    }
}

extension AppleCredentialProvider: ASAuthorizationControllerPresentationContextProviding {
    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            let active = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
            if let window = active?.windows.first(where: \.isKeyWindow) ?? active?.windows.first {
                return window
            }
            if let scene = active {
                return ASPresentationAnchor(windowScene: scene)
            }
            return ASPresentationAnchor()
        }
    }
}
