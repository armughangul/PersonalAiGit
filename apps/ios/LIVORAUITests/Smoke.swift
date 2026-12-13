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
