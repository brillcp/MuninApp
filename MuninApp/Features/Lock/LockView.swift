import SwiftUI

/// A view that presents the lock screen, from sign-in through unlock.
///
/// On macOS and in a wide iPad window, the logo and unlock actions appear
/// beside the artwork. On iPhone and in a narrow iPad window, the artwork
/// fills the screen and the actions sit on a card at the bottom. Because the
/// layout follows ``AppLayout``, it adapts to Split View and Slide Over.
struct LockView: View {
    /// The app's layout, which picks the lock screen's layout.
    @Environment(\.appLayout) private var appLayout

    var body: some View {
        switch appLayout {
        case .compact:
            LockFullScreenLayout()
        case .regular, .mac:
            LockSideBySideLayout()
        }
    }
}
