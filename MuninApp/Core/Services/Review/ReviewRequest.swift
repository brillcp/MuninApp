import StoreKit
import SwiftUI

/// Asks for an App Store rating when ``ReviewPrompt`` is due and the app
/// becomes active.
struct ReviewRequest: ViewModifier {
    /// The prompt that decides when to ask.
    @Environment(ReviewPrompt.self) private var reviewPrompt
    /// The action that shows the system's rating sheet.
    @Environment(\.requestReview) private var requestReview
    /// The scene's phase, which becomes active when the user comes back.
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.onChange(of: scenePhase, requestIfDue)
    }
}

private extension ReviewRequest {
    /// Shows the rating sheet if the prompt is due and the app just became active.
    func requestIfDue() {
        guard scenePhase == .active, reviewPrompt.isDue else { return }
        reviewPrompt.markShown()
        requestReview()
    }
}

extension View {
    /// Asks for an App Store rating when ``ReviewPrompt`` is due and the app becomes active.
    func requestsReview() -> some View {
        modifier(ReviewRequest())
    }
}
