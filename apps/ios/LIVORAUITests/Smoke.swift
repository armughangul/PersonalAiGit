import XCTest

@MainActor final class Smoke: XCTestCase {
    func testExpenseSurvivesRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-previewDemo", "-screen=expense"]
        app.launch()
        let field = app.textFields["Amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        field.typeText("127")
        let merchant = app.textFields["Merchant (optional)"]
        merchant.tap()
        let identifier = "Demo " + UUID().uuidString.prefix(6)
        merchant.typeText(String(identifier))
        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Quick Add"].waitForExistence(timeout: 10))
        app.terminate()
        app.launchArguments = ["-previewDemo", "-screen=transactions"]
        app.launch()
        let saved = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", String(identifier))
        ).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 12))
    }
    func testDemoNavigationAndPersistence() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-previewDemo"]
        app.launch()
        XCTAssertTrue(app.buttons["Quick Add"].waitForExistence(timeout: 12))
        app.buttons["Quick Add"].tap()
        XCTAssertTrue(app.buttons["Expense"].waitForExistence(timeout: 4))
        app.buttons["Expense"].tap()
        let merchant = app.textFields["Merchant (optional)"]
        XCTAssertTrue(merchant.waitForExistence(timeout: 5))
        app.buttons["Cancel"].firstMatch.tap()
        for name in ["Finance", "ELIO", "Wellness", "Insights", "Today"] {
            let button = app.tabBars.buttons[name]
            XCTAssertTrue(button.waitForExistence(timeout: 4))
            button.tap()
            XCTAssertTrue(button.isSelected)
        }
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Quick Add"].waitForExistence(timeout: 10))
    }
}

extension Smoke {
    func testBriefingRouteAndPrivacyMask() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-previewDemo", "-screen=morning"]
        app.launch()
        let answer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Good morning,"))
            .firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 15))
        app.tabBars.buttons["Today"].tap()
        let hide = app.buttons["Hide balances"]
        XCTAssertTrue(hide.waitForExistence(timeout: 5))
        hide.tap()
        app.tabBars.buttons["ELIO"].tap()
        XCTAssertTrue(app.staticTexts["Hidden in privacy mode"].firstMatch.waitForExistence(timeout: 6))
        app.tabBars.buttons["Today"].tap()
        app.buttons["Show balances"].tap()
    }
    func testStatementFormatSwitch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-previewDemo", "-screen=import"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Review import"].waitForExistence(timeout: 10))
        let picker = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Statement format")).firstMatch
        guard picker.waitForExistence(timeout: 4) else {
            XCTFail("Statement picker missing")
            return
        }
        picker.tap()
        let choice = app.buttons["Bank • positive is income"].firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
        XCTAssertTrue(app.buttons["Choose from Files"].firstMatch.waitForExistence(timeout: 5))
    }
}

extension Smoke {
    private func launchLogin() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-previewWelcome", "-screen=login", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 15))
        return app
    }

    func testAuthRegistrationAndConsent() {
        let app = launchLogin()
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["auth.feedback"].waitForExistence(timeout: 4))
        app.buttons["auth.switch"].tap()
        XCTAssertTrue(app.textFields["auth.name"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.secureTextFields["auth.confirm"].exists)
        let consent = app.buttons["auth.consent"]
        XCTAssertFalse(consent.isSelected)
        consent.tap()
        XCTAssertTrue(consent.isSelected)
        app.buttons["auth.policy"].tap()
        let policy = app.navigationBars["Privacy and terms"]
        XCTAssertTrue(policy.waitForExistence(timeout: 4))
        policy.buttons.firstMatch.tap()
        XCTAssertTrue(consent.waitForExistence(timeout: 4))
        XCTAssertTrue(consent.isSelected)
        app.buttons["auth.switch"].tap()
        XCTAssertTrue(app.buttons["auth.forgot"].waitForExistence(timeout: 4))
    }

    func testAuthPasswordAndRecovery() {
        let app = launchLogin()
        let email = app.textFields["auth.email"]
        email.tap()
        email.typeText("sample@example.com")
        app.buttons["auth.forgot"].tap()
        XCTAssertTrue(app.staticTexts["Reset password"].waitForExistence(timeout: 4))
        XCTAssertEqual(email.value as? String, "sample@example.com")
        app.buttons["auth.switch"].tap()
        app.buttons["auth.verify"].tap()
        XCTAssertTrue(app.textFields["auth.code"].waitForExistence(timeout: 4))
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["auth.feedback"].waitForExistence(timeout: 4))
        app.buttons["auth.switch"].tap()
        XCTAssertTrue(app.buttons["auth.forgot"].waitForExistence(timeout: 4))
        let password = app.secureTextFields["auth.password"]
        password.tap()
        password.typeText("sample")
        let eye = app.buttons["auth.reveal.password"]
        eye.tap()
        let visible = app.textFields["auth.password"]
        XCTAssertTrue(visible.waitForExistence(timeout: 4))
        XCTAssertEqual(visible.value as? String, "sample")
        eye.tap()
        XCTAssertTrue(password.waitForExistence(timeout: 4))
    }
}

extension Smoke {
    func testAuthSignupKeyboardAndValidation() {
        let app = launchLogin()
        app.buttons["auth.switch"].tap()
        let name = app.textFields["auth.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 4))
        name.tap()
        name.typeText("Example\n")
        app.textFields["auth.email"].typeText("sample@example.com\n")
        // Decline the system-generated password so we can exercise a mismatched pair.
        if app.buttons["Fill Strong Password"].waitForExistence(timeout: 2) {
            app.buttons["Close"].tap()
        }
        app.secureTextFields["auth.password"].typeText("example12345\n")
        app.secureTextFields["auth.confirm"].typeText("different123\n")
        let feedback = app.descendants(matching: .any)["auth.feedback"]
        XCTAssertTrue(feedback.waitForExistence(timeout: 5))
        XCTAssertTrue(feedback.label.contains("match"), feedback.debugDescription)
        XCTAssertFalse(app.buttons["auth.consent"].isSelected)
    }
}

extension Smoke {
    func testElioKeyboard() {
        let app = XCUIApplication()
        app.launchArguments = ["-previewDemo", "-screen=elio"]
        app.launch()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        field.typeText("hello")
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 3))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.23)).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 3))
        XCTAssertEqual((field.value as? String)?.trimmingCharacters(in: .whitespaces), "hello")
        field.tap()
        XCTAssertTrue(app.buttons["Hide keyboard"].waitForExistence(timeout: 3))
        app.buttons["Hide keyboard"].tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 3))
    }

    func testElioMicrophone() {
        let app = XCUIApplication()
        app.launchArguments = ["-previewDemo", "-screen=elio"]
        app.launch()
        let mic = app.buttons["Voice entry"]
        XCTAssertTrue(mic.waitForExistence(timeout: 12))
        mic.tap()
        let start = app.buttons["Start speaking"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 4) {
            alert.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Allow' AND label CONTAINS[c] 'Don'")).firstMatch.tap()
        }
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Allow Speech'")).firstMatch.waitForExistence(timeout: 6))
        XCTAssertEqual(app.state, .runningForeground)
    }
}
