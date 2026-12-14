import SwiftUI

/// A guide to enabling the app as an AutoFill provider.
///
/// Explains the benefit, lists the steps for the current platform, and offers
/// buttons for the system prompt and for opening Settings.
struct AutoFillSetupView: View {
    /// The AutoFill setup state, which tells whether AutoFill is on.
    @Environment(AutoFillSetup.self) private var autoFill
    /// The action that closes the guide.
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s24) {
                    Image(systemName: DesignKit.Icon.autoFill)
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                    Text("autofill.setup.turnOn")
                        .font(.title.weight(.semibold))
                    Text("autofill.setup.message")
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
                        ForEach(steps) { step in
                            AutoFillStepRow(number: step.number, text: step.text)
                        }
                    }
                    if autoFill.isEnabled == true {
                        Label("autofill.setup.done", systemImage: DesignKit.Icon.copied)
                            .foregroundStyle(.tint)
                    } else {
                        VStack(spacing: DesignKit.Spacing.Primitive.s12) {
                            Button("autofill.setup.turnOn", action: turnOn)
                                .buttonStyle(.glassProminent)
                            Button("autofill.setup.openSettings", action: openSettings)
                        }
                        .buttonSizing(.flexible)
                        .controlSize(.large)
                    }
                }
                .padding(DesignKit.Spacing.Primitive.s24)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm, action: dismiss.callAsFunction)
                }
            }
        }
        .task(autoFill.refresh)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .frameOnMac(width: 460, height: 560)
    }
}

private extension AutoFillSetupView {
    /// The Settings steps for the current platform, numbered from one.
    var steps: [AutoFillStep] {
        #if os(macOS)
        let texts: [LocalizedStringKey] = ["autofill.setup.step1.mac", "autofill.setup.step2", "autofill.setup.step3.mac", "autofill.setup.step4"]
        #else
        let texts: [LocalizedStringKey] = ["autofill.setup.step1.ios", "autofill.setup.step2", "autofill.setup.step3.ios", "autofill.setup.step4"]
        #endif
        return texts.enumerated().map { AutoFillStep(number: $0.offset + 1, text: $0.element) }
    }

    /// Shows the system prompt to enable the app as an AutoFill provider.
    func turnOn() {
        Task { await autoFill.turnOn() }
    }

    /// Opens the AutoFill & Passwords page in Settings.
    func openSettings() {
        Task { await autoFill.openSettings() }
    }
}

/// A step in the guide to enabling AutoFill, identified by its number.
private struct AutoFillStep: Identifiable {
    /// The step's one-based number.
    let number: Int
    /// The step's instruction.
    let text: LocalizedStringKey

    /// The step's number, which is unique within the guide.
    var id: Int { number }
}
