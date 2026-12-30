import XCTest

/// Captures the App Store screenshots. Skipped unless DEMO_DATA points at a folder made by
/// `sudoku-tool demo`. See Store/README.md.
final class StoreScreenshots: XCTestCase {
    private let app = XCUIApplication()

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
    private func tap(_ label: String) {
        let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 8), label)
        b.tap()
    }

    func testCapture() throws {
        let data = ProcessInfo.processInfo.environment["DEMO_DATA"] ?? ""
        try XCTSkipIf(data.isEmpty, "Only runs when making store screenshots")
        XCUIDevice.shared.orientation = .portrait
        app.launchEnvironment["TEST_DATA"] = data
        app.launch()

        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        shot("home")
        tap("Medium"); tap("Continue")
        XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout: 8))
        app.buttons.matching(NSPredicate(format: "label MATCHES 'Row 5, column ., [1-9].*'")).firstMatch.tap()
        shot("play")
        tap("Close and save")
        tap("Expert"); tap("Continue"); tap("Hint"); tap("Show me")
        shot("hint")
        tap("Close and save")
        tap("Starter"); XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout: 8))
        tap("Close and save")
        app.buttons["Progress"].firstMatch.tap(); shot("badges")
        app.buttons["Daily"].firstMatch.tap(); shot("daily")
        app.buttons["Learn"].firstMatch.tap(); shot("learn")
        app.buttons["Play"].firstMatch.tap()
        tap("Robin"); tap("Sam")
        tap("Medium"); tap("Continue")
        XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout: 8))
        app.buttons.matching(NSPredicate(format: "label MATCHES 'Row 5, column ., [1-9].*'")).firstMatch.tap()
        shot("dark")
        tap("Close and save")
        tap("Sam"); tap("Robin")
    }
}
