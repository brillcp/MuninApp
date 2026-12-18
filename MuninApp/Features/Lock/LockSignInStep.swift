import AuthenticationServices
import SwiftUI

/// A step that offers Sign in with Apple.
///
/// In Debug builds with the `-testUser` launch argument, it offers to sign in
/// as ``TestUser`` instead.
struct LockSignInStep: View {
    /// The sign-in state that handles the Sign in with Apple request.
    @Environment(AuthManager.self) private var auth
    /// The app's layout. On iOS, the Cancel button spans the panel's width.
    @Environment(\.appLayout) private var appLayout
    /// The color scheme, which picks the button's style.
    @Environment(\.colorScheme) private var colorScheme

    /// The action that returns to unlocking, or `nil` to hide Cancel.
    ///
    /// Set when switching accounts.
    var onCancel: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s24) {
            #if DEBUG
            if TestUser.isEnabled {
                PrimaryButton("Sign In as Test User", action: auth.signInAsTestUser)
                    .buttonSizing(.flexible)
            } else {
                signInWithApple
            }
            #else
            signInWithApple
            #endif

            if let onCancel {
                PrimaryButton("global.cancel", style: .tertiary, action: onCancel)
                    .frame(maxWidth: appLayout == .mac ? nil : .infinity)
            }
        }
    }
}

private extension LockSignInStep {
    /// The Sign in with Apple button, with a spinner while signing in.
    var signInWithApple: some View {
        SignInWithAppleButton(.signIn) { request in
            auth.prepare(request)
        } onCompletion: { result in
            Task { await auth.complete(result) }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(maxWidth: .infinity, maxHeight: DesignKit.Spacing.Primitive.s56)
        .controlSize(.large)
        .clipShape(.capsule)
        .opacity(auth.isSigningIn ? 0.6 : 1)
        .overlay {
            if auth.isSigningIn { AccentSpinner(size: DesignKit.Spacing.Primitive.s24) }
        }
    }
}
