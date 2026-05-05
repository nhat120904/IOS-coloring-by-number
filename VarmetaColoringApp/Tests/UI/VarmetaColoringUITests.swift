import XCTest

final class VarmetaColoringUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testLaunchesIntoMainShell() throws {
        let app = XCUIApplication()
        app.launchArguments = ["UITEST_MODE", "UITEST_SKIP_ONBOARDING"]
        app.launch()

        XCTAssertTrue(app.buttons["Home"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Good morning,"].waitForExistence(timeout: 5))
    }

    func testDailyPickPreviewAndEditorFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["UITEST_MODE", "UITEST_SKIP_ONBOARDING"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Moonlit forest"].waitForExistence(timeout: 5))
        app.staticTexts["Moonlit forest"].firstMatch.tap()

        XCTAssertTrue(app.buttons["Start coloring"].waitForExistence(timeout: 5))
        app.buttons["Start coloring"].tap()

        XCTAssertTrue(app.staticTexts["Moonlit forest"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["xmark"].firstMatch.exists)
    }
}
