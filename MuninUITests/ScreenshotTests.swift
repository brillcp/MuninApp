import XCTest

/// Takes the App Store screenshots with fastlane snapshot.
///
/// Each test launches the app as the test user with the demo vault (see
/// `DemoVault` in the app) and saves screens under the names AppScreens
/// expects, such as `3-codes`, numbered in App Store order. The iPad set stops
/// at `5-cards`. Run them with `bundle exec fastlane screenshots`.
@MainActor
final class ScreenshotTests: XCTestCase {
    /// The demo vault's master password. Digits and dashes type the same with
    /// every language's keyboard, which follows the app's language.
    private let masterPassword = "4242-1717-9393"
    /// The password typed while choosing a master password, which meets every
    /// requirement. What's typed isn't checked, so the keyboard's letters don't matter.
    private let newMasterPassword = "Raven-42-Hugin"

    /// The lock screen, on its own so it can be retaken alone with `tests:testLock`.
    func testLock() {
        let app = launch(demo: "vault")
        XCTAssertTrue(app.buttons["lock.useMasterPassword"].waitForExistence(timeout: 30))
        snapshot("1-lock")
    }

    /// The passwords, 2FA, passkeys, and cards, in one launch. On iPad, each
    /// list shows its first item beside it.
    func testMainScreens() {
        let app = launch(demo: "vault")
        unlock(app)

        let passwordRow = app.descendants(matching: .any)["passwords.row"].firstMatch
        XCTAssertTrue(passwordRow.waitForExistence(timeout: 30))
        if isPad { passwordRow.tap() }
        snapshot("2-vault")

        open("twoFactor", tabIndex: 1, in: app)
        let codeRow = app.descendants(matching: .any)["codes.row"].firstMatch
        XCTAssertTrue(codeRow.waitForExistence(timeout: 30))
        codeRow.tap()
        snapshot("3-codes")

        open("passkeys", tabIndex: 2, in: app)
        let passkeyRow = app.staticTexts["github.com"].firstMatch
        XCTAssertTrue(passkeyRow.waitForExistence(timeout: 30))
        if isPad { passkeyRow.tap() }
        snapshot("4-passkeys")

        open("cards", tabIndex: 3, in: app)
        let cardRow = app.staticTexts["Everyday Visa"].firstMatch
        XCTAssertTrue(cardRow.waitForExistence(timeout: 30))
        if isPad { cardRow.tap() }
        snapshot("5-cards")
    }

    /// Choosing a master password during onboarding, with every requirement met.
    func testMasterPassword() throws {
        try XCTSkipIf(isPad, "The iPad set has no master password screenshot.")
        let app = launch(demo: nil)
        let getStarted = app.buttons["welcome.getStarted"]
        XCTAssertTrue(getStarted.waitForExistence(timeout: 30))
        getStarted.tap()
        type(newMasterPassword, into: app.secureTextFields["masterPassword.field"])
        type(newMasterPassword, into: app.secureTextFields["masterPassword.confirm"])
        app.scrollViews["masterPassword.form"].swipeDown()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        snapshot("6-encrypted")
    }

    /// The confirmation before importing the demo vault into an empty one.
    func testImport() throws {
        try XCTSkipIf(isPad, "The iPad set has no import screenshot.")
        let app = launch(demo: "import")
        unlock(app)
        let message = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "22")).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        snapshot("7-import")
    }
}

private extension ScreenshotTests {
    /// A Boolean value that indicates whether the tests run on an iPad.
    var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    /// Launches the app as the test user in the language snapshot chose,
    /// in landscape on iPad.
    ///
    /// - Parameter demo: The demo vault mode, such as `vault`, or `nil` for a first launch.
    /// - Returns: The launched app.
    func launch(demo: String?) -> XCUIApplication {
        continueAfterFailure = false
        if isPad { XCUIDevice.shared.orientation = .landscapeLeft }
        let app = XCUIApplication()
        setupSnapshot(app)
        app.launchArguments += ["-testUser"]
        if let demo { app.launchArguments += ["-demoVault", demo] }
        app.launch()
        return app
    }

    /// Unlocks the demo vault with its master password.
    func unlock(_ app: XCUIApplication) {
        let useMasterPassword = app.buttons["lock.useMasterPassword"]
        XCTAssertTrue(useMasterPassword.waitForExistence(timeout: 30))
        useMasterPassword.tap()
        type(masterPassword + "\n", into: app.secureTextFields["lock.masterPassword"])
    }

    /// Opens a section: from the iPad sidebar by its identifier, or from the
    /// iPhone tab bar by its position, where the identifier may not reach.
    ///
    /// - Parameters:
    ///   - section: The section's identifier suffix, such as `twoFactor`.
    ///   - tabIndex: The section's position in the tab bar.
    ///   - app: The running app.
    func open(_ section: String, tabIndex: Int, in app: XCUIApplication) {
        let item = app.descendants(matching: .any)["section.\(section)"].firstMatch
        if item.waitForExistence(timeout: 3), item.isHittable {
            item.tap()
        } else {
            app.tabBars.buttons.element(boundBy: tabIndex).tap()
        }
    }

    /// Types text into a field once it appears.
    func type(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 30))
        field.tap()
        field.typeText(text)
    }
}
