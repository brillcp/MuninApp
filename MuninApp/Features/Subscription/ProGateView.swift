import SwiftUI

/// The sheet that ``ProAccessGate`` presents when an action needs an account
/// or a subscription.
///
/// Before sign-in, it offers Sign in with Apple, which saves the vault created
/// during onboarding. While the vault opens and the subscription loads, it
/// shows a spinner. Without an active subscription, it shows the paywall with
/// the free trial.
struct ProGateView: View {
    /// The sign-in state, which decides the first step.
    @Environment(AuthManager.self) private var auth
    /// The vault session, which opens after sign-in.
    @Environment(VaultSession.self) private var session
    /// The subscription state, which decides whether the paywall shows.
    @Environment(SubscriptionManager.self) private var subscriptions
    /// The action that closes the sheet.
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if !auth.isSignedIn {
            signIn
        } else if session.state == .unlocked, subscriptions.status != nil {
            PaywallView()
        } else {
            loading
        }
    }
}

private extension ProGateView {
    /// The Sign in with Apple step, with the button at the bottom.
    var signIn: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DesignKit.Spacing.Primitive.s24) {
                    AppIcon(size: 96)
                    VStack(spacing: DesignKit.Spacing.Primitive.s12) {
                        Text("gate.signIn.title")
                            .font(.title.weight(.semibold))
                        Text("gate.signIn.message")
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    if let error = auth.signInError {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
                .frame(maxWidth: 420)
                .padding(DesignKit.Spacing.Primitive.s24)
                .frame(maxWidth: .infinity)
            }
            .safeAreaBar(edge: .bottom) {
                LockSignInStep()
                    .frame(maxWidth: 420)
                    .padding(DesignKit.Spacing.Primitive.s24)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel, action: dismiss.callAsFunction)
                        .tint(.primary)
                }
            }
        }
        .frameOnMac(minWidth: 460, minHeight: 480)
    }

    /// A spinner while the vault opens and the subscription loads, with the
    /// error and Try Again if loading the subscription failed.
    var loading: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s16) {
            if let error = subscriptions.errorMessage {
                Text(error)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("global.tryAgain", action: retry)
                    .buttonStyle(.glass)
            } else {
                AccentSpinner(size: DesignKit.Spacing.Primitive.s24)
            }
        }
        .padding(DesignKit.Spacing.Primitive.s24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frameOnMac(minWidth: 460, minHeight: 480)
    }

    /// Loads the subscription status again.
    func retry() {
        Task { await subscriptions.refreshStatus() }
    }
}
