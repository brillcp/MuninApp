import SwiftUI

/// A lock screen layout with full-screen artwork and the unlock actions on a glass card at the bottom.
///
/// Used in the compact layout: on iPhone, and on iPad in a narrow window.
struct LockFullScreenLayout: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Color.clear
            .safeAreaBar(edge: .bottom) {
                LockPanel(isOnGlass: true)
                    .buttonSizing(.flexible)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                Color.clear
                    .overlay {
                        Image(colorScheme == .light ? DesignKit.Asset.lockArtwork : DesignKit.Asset.lockArtworkDark)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
                    .ignoresSafeArea()
            }
//            .environment(\.colorScheme, .dark)
    }
}
