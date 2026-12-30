import XCTest

/// Plays the app the way a person would, on throwaway data.
final class PlayTests: XCTestCase {
    private var app = XCUIApplication()
    private let data = "ui-\(UUID().uuidString)"

    override func setUp() async throws { 
        continueAfterFailure = false
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
    }

    private func launch(_ extra: [String] = []) {
        app.launchArguments = extra
        app.launchEnvironment["TEST_DATA"] = data
        app.launch()
    }
    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = app.buttons[label].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 8), "No button “\(label)”", file: file, line: line)
        b.tap()
    }
    private func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let e = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(e.waitForExistence(timeout: 8), "Can't see “\(text)”", file: file, line: line)
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Reads the board through its accessibility labels, like VoiceOver would.
    private func readBoard() -> [Int] {
        // One snapshot is far faster than asking for 81 labels one at a time.
        let pattern = #/^Row (\d), column (\d), (\d)?/#
        var out = [Int](repeating: 0, count: 81)
        func walk(_ e: XCUIElementSnapshot) {
            if let m = e.label.firstMatch(of: pattern) { out[(Int(m.1)! - 1) * 9 + Int(m.2)! - 1] = m.3.flatMap { Int($0) } ?? 0 }
            e.children.forEach(walk)
        }
        if let root = try? app.snapshot() { walk(root) }
        return out
    }
    private func cell(_ i: Int, _ rest: String) -> String { "Row \(i / 9 + 1), column \(i % 9 + 1), \(rest)" }

    func testTutorial() {
        launch()
        app.textFields["Name"].tap()
        app.textFields["Name"].typeText("Robin\n")
        tap("I'm new to sudoku")
        tap("Next")
        tap("9"); see("There's already a 9 in this row")
        shot("tutorial-wrong")
        tap("6"); tap("Next")
        tap("7"); tap("Next")
        tap("4"); tap("Next")
        tap("row 7, column 9, empty"); see("already has a 1")
        shot("tutorial-scan")
        tap("row 9, column 7, empty"); tap("Next")
        tap("Note 1"); tap("Note 2"); shot("tutorial-notes"); tap("Next")
        tap("Play a Starter puzzle")
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 8))
    }

    func testStarterPuzzle() {
        launch()
        app.textFields["Name"].tap()
        app.textFields["Name"].typeText("Robin\n")
        tap("I know how to play")
        tap("Starter, One number missing at a time")
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 8))
        let board = readBoard()
        let blanks = board.indices.filter { board[$0] == 0 }
        XCTAssertEqual(blanks.count, 9)
        for i in 0..<9 {
            XCTAssertEqual(blanks.count { $0 / 9 == i }, 1)
            XCTAssertEqual(blanks.count { $0 % 9 == i }, 1)
        }
        shot("starter-new")
        for (n, c) in blanks.enumerated() {
            let row = Set((0..<9).map { board[c / 9 * 9 + $0] })
            let right = (1...9).first { !row.contains($0) }!
            tap(cell(c, "empty"))
            if n == 0 {
                tap("\(right % 9 + 1)"); see("Not \(right % 9 + 1). There's already one in")
                shot("starter-wrong")
            }
            tap("\(right)")
            if n < 8 { see("Correct! \(right) completes") }
            if n == 1 { shot("starter-right") }
        }
        see("Solved"); see("New badge: First Light")
        shot("results")
        tap("Another Starter puzzle")
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 8))
        let fresh = readBoard()
        XCTAssertEqual(fresh.count { $0 == 0 }, 9)
        XCTAssertNotEqual(fresh, board)
        tap("Close and save")
        XCTAssertTrue(app.buttons["Robin, level 1"].waitForExistence(timeout: 5))
        app.buttons["Progress"].firstMatch.tap()
        see("of 81 badges"); shot("badges")
    }

    func testNotesHintsAndResume() {
        launch()
        tap("I know how to play")
        shot("home")
        tap("Medium, Notes start to help")
        XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout: 8))
        tap("More"); tap("Fill in all notes"); shot("medium-notes")
        // Follow hints until one places a number.
        for _ in 0..<12 {
            if !app.buttons["Show me"].exists { tap("Hint") }
            tap("Show me")
            let place = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Place '")).firstMatch
            if place.waitForExistence(timeout: 1) { shot("hint"); place.tap(); break }
            shot("hint-notes")
            app.buttons.matching(NSPredicate(format: "label IN {'Remove notes', \"Got it, what's next?\"}")).firstMatch.tap()
            if app.buttons["Close hint"].exists == false { continue }
        }
        tap("Pause"); see("Paused"); shot("paused"); tap("Resume")
        let before = readBoard()

        // Kill the app mid-game. Nothing may be lost.
        app.terminate()
        launch()
        tap("Medium, Notes start to help, Continue")
        tap("Continue")
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 8))
        XCTAssertEqual(readBoard(), before)
        tap("Close and save")
        XCTAssertTrue(app.buttons["Medium, Notes start to help, Continue"].waitForExistence(timeout: 5))
    }

    func testProfilesThemesAndTabs() {
        launch()
        tap("I know how to play")
        tap("Settings"); tap("Arcade"); shot("settings")
        // Apple requires the privacy policy to be reachable inside the app.
        let privacy = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Privacy policy'")).firstMatch
        for _ in 0..<6 where !(privacy.exists && privacy.isHittable) { app.swipeUp() }
        XCTAssertTrue(privacy.isHittable); shot("about"); tap("Done")
        shot("home-arcade")
        tap("Expert, Wings and fish")
        XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout: 8))
        shot("game-arcade")
        XCUIDevice.shared.orientation = .landscapeLeft
        // Everything needed to play must still be on screen when the device is turned.
        for name in ["Hint", "Notes", "Undo", "1", "9"] {
            // Wait out the rotation animation before judging.
            let shown = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: app.buttons[name])
            if XCTWaiter.wait(for: [shown], timeout: 5) != .completed { shot("landscape-problem"); XCTFail("\(name) can't be tapped in landscape") }
        }
        shot("game-landscape")
        XCUIDevice.shared.orientation = .portrait
        tap("Close and save")
        tap("Player 1, level 1")
        tap("Add a player")
        app.textFields["Name"].tap()
        app.textFields["Name"].typeText("Sam\n")
        tap("Add")
        XCTAssertTrue(app.buttons["Sam, level 1"].waitForExistence(timeout: 5), "adding a player switches to them")
        tap("Sam, level 1"); shot("players"); tap("Done")
        tap("Type in a puzzle, From a newspaper, book or friend"); shot("editor"); tap("Cancel")
        app.buttons["Daily"].firstMatch.tap(); shot("daily")
        app.buttons["Learn"].firstMatch.tap(); shot("learn")
        let row = app.buttons["X-Wing, A rectangle that pins down one digit."]
        while !row.isHittable { app.swipeUp() }
        row.tap()
        tap("Show the pattern"); shot("lesson-pattern")
        tap("Show the result"); shot("lesson-result")
    }
}
