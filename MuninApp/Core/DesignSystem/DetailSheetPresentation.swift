import SwiftUI

/// Presents a detail view in a sheet when it's in one: in its own navigation
/// stack, at half height, which can be pulled up to full height.
///
/// Elsewhere, such as in a `NavigationSplitView` column or the macOS panel,
/// the detail shows as it is. See ``ListDetailContainer``.
struct DetailSheetPresentation: ViewModifier {
    /// A Boolean value that indicates whether the detail is in a sheet.
    let isInSheet: Bool

    func body(content: Content) -> some View {
        if isInSheet {
            NavigationStack { content }
                .presentationDetents([.medium, .large])
                .presentationBackground(.background)
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
        }
    }
}

extension View {
    /// Presents a detail view in a sheet when it's in one; see ``DetailSheetPresentation``.
    func detailSheetPresentation(_ isInSheet: Bool) -> some View {
        modifier(DetailSheetPresentation(isInSheet: isInSheet))
    }
}
