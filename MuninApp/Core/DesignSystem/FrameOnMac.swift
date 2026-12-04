import SwiftUI

extension View {
    /// Sets the smallest size of a sheet or window on macOS, where it doesn't
    /// size itself to the screen. On iOS, the view keeps the system's size.
    ///
    /// - Parameters:
    ///   - minWidth: The smallest width on macOS.
    ///   - minHeight: The smallest height on macOS.
    func frameOnMac(minWidth: CGFloat, minHeight: CGFloat) -> some View {
        #if os(macOS)
        frame(minWidth: minWidth, minHeight: minHeight)
        #else
        self
        #endif
    }

    /// Sets a fixed size for a sheet or window on macOS, where it doesn't size
    /// itself to the screen. On iOS, the view keeps the system's size.
    ///
    /// - Parameters:
    ///   - width: The width on macOS.
    ///   - height: The height on macOS.
    func frameOnMac(width: CGFloat, height: CGFloat) -> some View {
        #if os(macOS)
        frame(width: width, height: height)
        #else
        self
        #endif
    }
}
