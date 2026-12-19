import SwiftUI

/// The artwork on the trailing side of the lock screen.
struct LockArtwork: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(colorScheme == .light ? DesignKit.Asset.lockArtwork : DesignKit.Asset.lockArtworkDark)
            .resizable()
            .scaledToFit()
    }
}
