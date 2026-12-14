import Foundation
@testable import MuninApp
import Testing

@Suite("Pro access gate")
struct ProAccessGateTests {
    /// Returns a gate over an unlocked session whose subscription has loaded
    /// with the given status.
    private func makeGate(required: Bool, active: Bool) async throws -> (ProAccessGate, SubscriptionManager, FakeMuninAPI) {
        let (session, api, user) = try await makeUnlockedSession()
        api.subscriptionStatus = SubscriptionStatus(required: required, active: active, billingIssue: nil)
        let subscriptions = SubscriptionManager(api: api, user: user)
        await subscriptions.refreshStatus()
        return (ProAccessGate(user: user, session: session, subscriptions: subscriptions), subscriptions, api)
    }

    @Test("Runs the action at once with access")
    func withAccess() async throws {
        let (gate, _, _) = try await makeGate(required: true, active: true)
        var runs = 0

        gate.perform { runs += 1 }

        #expect(runs == 1)
        #expect(!gate.isPresented)
        #expect(!gate.hasOpened)
    }

    @Test("Without access, opens and runs the action once access is granted")
    func grantsAccess() async throws {
        let (gate, subscriptions, api) = try await makeGate(required: true, active: false)
        var runs = 0

        gate.perform { runs += 1 }
        #expect(runs == 0)
        #expect(gate.isPresented)
        #expect(gate.hasOpened)

        api.subscriptionStatus = SubscriptionStatus(required: true, active: true, billingIssue: nil)
        await subscriptions.refreshStatus()
        gate.accessChanged()
        #expect(!gate.isPresented)

        gate.sheetDismissed()
        #expect(runs == 1)
        gate.sheetDismissed()
        #expect(runs == 1)
    }

    @Test("Closing the sheet without access forgets the action")
    func dismissedWithoutAccess() async throws {
        let (gate, subscriptions, api) = try await makeGate(required: true, active: false)
        var runs = 0
        gate.perform { runs += 1 }

        gate.isPresented = false
        gate.sheetDismissed()
        api.subscriptionStatus = SubscriptionStatus(required: true, active: true, billingIssue: nil)
        await subscriptions.refreshStatus()
        gate.sheetDismissed()

        #expect(runs == 0)
    }

    @Test("Cancel closes the sheet and forgets the action")
    func cancel() async throws {
        let (gate, subscriptions, api) = try await makeGate(required: true, active: false)
        var runs = 0
        gate.perform { runs += 1 }

        gate.cancel()
        #expect(!gate.isPresented)
        api.subscriptionStatus = SubscriptionStatus(required: true, active: true, billingIssue: nil)
        await subscriptions.refreshStatus()
        gate.sheetDismissed()

        #expect(runs == 0)
    }

    @Test("Asks for sign-in before the user signs in")
    func signedOut() async throws {
        let (session, api, user) = try await makeUnlockedSession()
        let subscriptions = SubscriptionManager(api: api, user: user)
        await subscriptions.refreshStatus()
        user.isSignedIn = false
        let gate = ProAccessGate(user: user, session: session, subscriptions: subscriptions)
        var runs = 0

        gate.perform { runs += 1 }

        #expect(!gate.hasAccess)
        #expect(gate.isPresented)
        #expect(runs == 0)
    }
}
