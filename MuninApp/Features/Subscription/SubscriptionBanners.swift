import SwiftUI

/// A view that shows the read-only or billing issue banner at the bottom of a
/// list, or another banner when neither applies.
///
/// On macOS, the banners start after the sidebar.
struct SubscriptionBanners<Fallback: View>: View {
    /// The subscription state, which decides which banner shows.
    @Environment(SubscriptionManager.self) private var subscriptions
    /// The width the macOS sidebar covers, which the banners start after.
    @Environment(\.sidebarWidth) private var sidebarWidth

    /// The banner to show when the subscription needs no banner.
    @ViewBuilder let fallback: Fallback

    var body: some View {
        Group {
            if subscriptions.isReadOnly {
                ReadOnlyBanner()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if subscriptions.isInGracePeriod {
                BillingIssueBanner()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                fallback
            }
        }
        .padding(.leading, sidebarWidth)
        .animation(DesignKit.Motion.banner, value: banner)
    }
}

private extension SubscriptionBanners {
    /// The subscription banners that can show.
    enum Banner {
        /// The vault is read-only.
        case readOnly
        /// The App Store couldn't renew the subscription.
        case billingIssue
        /// Neither applies, so the fallback shows.
        case none
    }

    /// The banner the subscription calls for, which the slide-in animates on.
    var banner: Banner {
        if subscriptions.isReadOnly { return .readOnly }
        if subscriptions.isInGracePeriod { return .billingIssue }
        return .none
    }
}

extension SubscriptionBanners where Fallback == EmptyView {
    /// Creates the subscription banners with nothing shown when neither applies.
    init() {
        fallback = EmptyView()
    }
}
