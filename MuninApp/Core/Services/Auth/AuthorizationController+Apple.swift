import AuthenticationServices
import SwiftUI

extension AuthorizationController {
    /// Asks the user to confirm with Sign in with Apple and returns a fresh
    /// authorization code.
    ///
    /// Account deletion sends the code so the server can exchange it for the
    /// user's Apple tokens and revoke them, as Apple requires. The sheet
    /// appears in the window of the view that provided the controller.
    ///
    /// - Returns: The authorization code, or `nil` if the user dismissed the sheet.
    func appleAuthorizationCode() async throws -> String? {
        let result: ASAuthorizationResult
        do {
            result = try await performRequest(ASAuthorizationAppleIDProvider().createRequest())
        } catch let error as ASAuthorizationError where error.code == .canceled {
            return nil
        }
        guard case .appleID(let credential) = result,
              let data = credential.authorizationCode,
              let code = String(data: data, encoding: .utf8) else {
            throw ASAuthorizationError(.failed)
        }
        return code
    }
}
