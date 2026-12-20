#if os(macOS)
import SwiftUI

/// The artwork at the top of the menu bar's panel, in the light or dark
/// variant, scaled to the panel's width.
struct MenuBarHeader: View {
    /// The color scheme, which picks the light or dark artwork.
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(colorScheme == .light ? DesignKit.Asset.menuBarHeader : DesignKit.Asset.menuBarHeaderDark)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

#endif
