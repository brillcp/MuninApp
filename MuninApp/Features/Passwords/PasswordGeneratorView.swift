import SwiftUI

/// A view that generates a password and passes it to the editor.
///
/// The view generates a new password when it appears and whenever a setting
/// changes.
struct PasswordGeneratorView: View {
    /// The clipboard that copy actions use.
    @Environment(\.clipboard) private var clipboard
    /// The generator's settings.
    @State private var generator = PasswordGenerator()
    @State private var password = ""
    /// A counter that buttons increment to play a light haptic.
    @State private var hapticTaps = 0

    /// The action that Fill Password performs with the generated password.
    let onFill: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s0) {
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
                Text(password)
                    .font(.title3.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)

                HStack {
                    Label(strength.title, systemImage: DesignKit.Icon.passwordStrength)
                        .foregroundStyle(strength.color)
                    Spacer()
                    Button("passwordGenerator.regenerate", systemImage: DesignKit.Icon.regenerate) {
                        hapticTaps += 1
                        regenerate()
                    }
                    .labelStyle(.iconOnly)
                    Button("global.copy", systemImage: DesignKit.Icon.copy) {
                        hapticTaps += 1
                        clipboard.copySensitive(password)
                    }
                    .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)

                Button {
                    hapticTaps += 1
                    onFill(password)
                } label: {
                    Text("passwordGenerator.fillPassword").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
            .padding(.top)

            Form {
                LabeledContent("passwordGenerator.length") {
                    HStack {
                        Slider(value: $generator.sliderLength, in: 8...64, step: 1)
                        Text(generator.length, format: .number)
                            .monospacedDigit()
                            .frame(width: 28, alignment: .trailing)
                    }
                }
                Toggle("passwordGenerator.useCapitals", isOn: $generator.useCapitals)
                Toggle("passwordGenerator.useDigits", isOn: $generator.useDigits)
                Toggle("passwordGenerator.useSymbols", isOn: $generator.useSymbols)
            }
            .formStyle(.grouped)
        }
        .frame(minWidth: 340, idealWidth: 380)
        .sensoryFeedback(.impact(weight: .light), trigger: hapticTaps)
        .onAppear(perform: regenerate)
        .onChange(of: generator.length) { regenerate() }
        .onChange(of: generator.useCapitals) { regenerate() }
        .onChange(of: generator.useDigits) { regenerate() }
        .onChange(of: generator.useSymbols) { regenerate() }
        .presentationDetents([.medium, .large])
    }
}

private extension PasswordGeneratorView {
    /// The strength label and color, based on the password's entropy.
    ///
    /// Below 60 bits is weak, below 80 bits is good, and 80 bits or more is strong.
    var strength: (title: LocalizedStringKey, color: Color) {
        switch generator.entropy {
        case ..<60:  return ("passwordGenerator.strength.weak", .red)
        case ..<80:  return ("passwordGenerator.strength.good", .orange)
        default:     return ("passwordGenerator.strength.strong", .green)
        }
    }

    /// Generates a new password with the current settings.
    func regenerate() {
        password = generator.generate()
    }
}
