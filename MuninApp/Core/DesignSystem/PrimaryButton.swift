import SwiftUI

/// A button in the app's glass styles that plays a light haptic on tap.
///
/// Use ``Style/primary`` for the main action, ``Style/secondary`` for
/// alternatives such as switching unlock method, ``Style/clear`` for icon
/// buttons on glass, and ``Style/tertiary`` for text links such as Cancel.
struct PrimaryButton: View {
    /// A counter incremented on each tap to trigger the haptic.
    @State private var taps = 0

    /// The title, or `nil` for an icon-only button.
    var title: LocalizedStringKey?
    /// The SF Symbol name, or `nil` for a text-only button.
    let systemImage: String?
    /// The visual style.
    let style: Style
    /// A Boolean value that indicates whether a spinner replaces the label.
    ///
    /// The button keeps its size while loading.
    let isLoading: Bool
    /// The action to perform on tap.
    let action: () -> Void

    /// Creates a button with a title, an icon, or both.
    ///
    /// - Parameters:
    ///   - title: The title, or `nil` for an icon-only button.
    ///   - systemImage: The SF Symbol name, or `nil` for a text-only button.
    ///   - style: The visual style.
    ///   - isLoading: A Boolean value that indicates whether to show a spinner.
    ///   - action: The action to perform on tap.
    init(
        _ title: LocalizedStringKey? = nil,
        systemImage: String? = nil,
        style: Style = .primary,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.style = style
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        styled(button)
            .controlSize(.large)
            .sensoryFeedback(.impact(weight: .light), trigger: taps)
    }
}

extension PrimaryButton {
    /// The visual styles of the button.
    enum Style {
        /// Prominent glass, for the main action.
        case primary
        /// Plain glass, for alternatives.
        case secondary
        /// Clear glass, for icon buttons.
        case clear
        /// Plain text without glass.
        case tertiary
    }
}

private extension PrimaryButton {
    /// The unstyled button.
    ///
    /// Its width comes from the `buttonSizing` set by the surrounding layout.
    var button: some View {
        Button(action: tap) {
            label
                .environment(\.openURL, OpenURLAction(handler: openLink))
                .opacity(isLoading ? 0 : 1)
                .overlay {
                    if isLoading {
                        AccentSpinner(size: DesignKit.Spacing.Primitive.s24, color: spinnerColor)
                    }
                }
                .padding(labelPadding)
                .contentShape(.capsule)
        }
        .animation(DesignKit.Motion.linear, value: isLoading)
    }

    /// Performs the action and triggers the haptic.
    func tap() {
        taps += 1
        action()
    }

    /// Treats a tap on an email address in the title as a tap on the button
    /// instead of opening it.
    func openLink(_ url: URL) -> OpenURLAction.Result {
        tap()
        return .handled
    }

    /// The title, the icon, or both.
    @ViewBuilder
    var label: some View {
        if let title, let systemImage {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .font(.title2)
            }
        } else if let title {
            Text(title)
        } else if let systemImage {
            Image(systemName: systemImage)
                .font(.title2)
        }
    }

    /// The spinner's color: white on the accent-colored primary button, where
    /// an accent-colored arc wouldn't show, and the accent color otherwise.
    var spinnerColor: Color {
        style == .primary ? .white : AccentSpinner.accentColor
    }

    /// The padding around the label, inside the button so the whole glass
    /// is tappable.
    var labelPadding: CGFloat {
        style == .clear ? DesignKit.Spacing.Primitive.s6 : DesignKit.Spacing.Primitive.s0
    }

    /// Applies the button's style.
    ///
    /// Each glass style is a distinct type, so each is applied in its own branch.
    @ViewBuilder
    func styled(_ button: some View) -> some View {
        switch style {
        case .primary:
            button
                .buttonStyle(.glassProminent)
                .fontWeight(.semibold)
        case .secondary:
            button
                .buttonStyle(.glass)
                .fontWeight(.semibold)
                .tint(.primary)
        case .clear:
            button
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive())
                .foregroundStyle(.primary)
        case .tertiary:
            button
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .tint(.primary)
                .font(.subheadline)
        }
    }
}
