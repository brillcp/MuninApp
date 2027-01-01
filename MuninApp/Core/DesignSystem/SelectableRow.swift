import SwiftUI

/// A list row for an item that has a detail.
///
/// In the compact layout, such as on iPhone, it's a plain row, and the list's
/// primary action opens the item's detail in a sheet. Elsewhere, it's a
/// navigation link that selects the item, inset past the macOS sidebar. See
/// ``ListDetailContainer``.
struct SelectableRow<ID: Hashable, Content: View>: View {
    /// The app's layout, which decides between a plain row and a link.
    @Environment(\.appLayout) private var appLayout
    /// The width the macOS sidebar covers, which the row starts after.
    @Environment(\.sidebarWidth) private var sidebarWidth

    /// The item's identifier, which the link selects.
    let id: ID
    /// The row's content.
    @ViewBuilder let content: Content

    var body: some View {
        if appLayout == .compact {
            content
                .contentShape(.rect)
        } else {
            NavigationLink(value: id) {
                content
                    .padding(.leading, sidebarWidth)
            }
        }
    }
}
