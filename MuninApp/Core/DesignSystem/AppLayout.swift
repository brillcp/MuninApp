import SwiftUI

/// How the app lays out its screens, decided once at the root from the
/// window's width.
///
/// Views read ``EnvironmentValues/appLayout`` instead of the horizontal size
/// class, because a split view's sidebar reports a compact width even in a
/// wide iPad window.
enum AppLayout {
    /// iPhone, or iPad in a narrow window: one column, with details in sheets.
    case compact
    /// iPad in a wide window: the list and the detail side by side.
    case regular
    /// Mac: the list, with the detail in a panel over it.
    case mac
}

extension EnvironmentValues {
    /// The app's layout, set by `resolvesAppLayout()` at the
    /// root.
    #if os(macOS)
    @Entry var appLayout: AppLayout = .mac
    #else
    @Entry var appLayout: AppLayout = .compact
    #endif
}

extension View {
    /// Sets the app's layout for this view and everything in it, from the
    /// window's width.
    ///
    /// Apply it at the root, above any split view, so it reads the window's
    /// width rather than a column's.
    func resolvesAppLayout() -> some View {
        modifier(ResolvesAppLayout())
    }
}

/// A modifier that sets the app's layout from the window's width.
private struct ResolvesAppLayout: ViewModifier {
    #if os(iOS)
    /// The window's horizontal size class, which picks between the compact
    /// and regular layouts.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    func body(content: Content) -> some View {
        content.environment(\.appLayout, layout)
    }

    /// The layout for the current window.
    private var layout: AppLayout {
        #if os(iOS)
        horizontalSizeClass == .regular ? .regular : .compact
        #else
        .mac
        #endif
    }
}
