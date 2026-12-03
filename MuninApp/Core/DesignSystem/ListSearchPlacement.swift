import SwiftUI

extension SearchFieldPlacement {
    /// The placement of a list's search field: always shown under the title
    /// on iOS, and in the toolbar on macOS.
    static var list: SearchFieldPlacement {
        #if os(iOS)
        .navigationBarDrawer(displayMode: .always)
        #else
        .toolbar
        #endif
    }
}
