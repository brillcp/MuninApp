import SwiftUI

/// A list with the selected item's detail, laid out for each platform.
///
/// On macOS, the detail floats over the list's trailing edge as a glass
/// panel. Selecting an item fills the panel without animation; one update
/// later, the panel slides and fades in. Switching between items doesn't
/// animate. While the panel closes, it keeps the last item so its content
/// animates out with it.
///
/// In the compact layout, such as on iPhone, tapping a row opens the detail in
/// a sheet, which the detail presents at half height. In the regular layout,
/// such as on iPad, the detail is a `NavigationSplitView` column. See
/// ``AppLayout``.
///
/// The password, card, and passkey lists all use it.
struct ListDetailContainer<Item: Identifiable & Equatable, ListContent: View, Detail: View>: View {
    /// The app's layout, which decides between a sheet and a column on iOS.
    @Environment(\.appLayout) private var appLayout
    /// A Boolean value that indicates whether the detail panel is visible on
    /// macOS. It follows the selection one update later.
    @State private var isDetailVisible = false
    /// The item shown in the detail panel on macOS. It persists after
    /// deselection so the panel animates out with its content.
    @State private var panelItem: Item?
    /// The item open in a sheet in the compact layout.
    @State private var sheetItem: Item?

    /// The selected item.
    let selectedItem: Item?
    /// Returns the current version of the item open in the sheet, or `nil`
    /// once it's deleted, so the sheet follows edits and closes itself.
    let currentItem: (Item.ID) -> Item?
    /// The list. Its argument opens a tapped item in a sheet in the compact
    /// layout; elsewhere, rows select their item instead.
    @ViewBuilder let list: (_ openSheet: @escaping (Item) -> Void) -> ListContent
    /// The detail of an item, or of nothing. Its second argument is `true`
    /// when the detail is in a sheet.
    @ViewBuilder let detail: (_ item: Item?, _ isInSheet: Bool) -> Detail

    var body: some View {
        #if os(macOS)
        NavigationStack {
            list(openSheet)
                .overlay(alignment: .trailing) {
                    if isDetailVisible {
                        detail(panelItem, false)
                    }
                }
                .onChange(of: selectedItem, selectionChanged)
                .animation(DesignKit.Motion.quickBouncy, value: isDetailVisible)
        }
        #else
        if appLayout == .compact {
            NavigationStack {
                list(openSheet)
            }
            .sheet(item: $sheetItem) { item in
                detail(currentItem(item.id), true)
            }
        } else {
            NavigationSplitView {
                list(openSheet)
            } detail: {
                detail(selectedItem, false)
            }
        }
        #endif
    }
}

private extension ListDetailContainer {
    /// Opens an item in the sheet, in the compact layout.
    func openSheet(_ item: Item) {
        sheetItem = item
    }

    /// Fills the panel with a newly selected item and shows or hides it.
    func selectionChanged(_ oldItem: Item?, _ newItem: Item?) {
        if let newItem { panelItem = newItem }
        isDetailVisible = newItem != nil
    }
}
