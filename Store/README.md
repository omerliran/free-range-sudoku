# App Store listing

Everything App Store Connect asks for. `python3 Store/check.py` checks it against Apple's limits.

## Answers for the forms

| Question | Answer |
|---|---|
| Bundle ID | `com.omerliran.freerangesudoku` |
| Primary category | Games: Puzzle, Board |
| Price | Free, no in-app purchases |
| App privacy | Data Not Collected |
| Age rating | "No" or "None" to every question about content |
| Made for Kids | No. That choice is locked after approval and adds extra rules |
| Third-party content | None |
| Encryption | None (already declared in the build) |
| Sign-in needed for review | No |

The text for each field is in `en-US`, and the note for Apple's reviewer is in `review-notes.txt`.

## Remake the screenshots

`sudoku-tool demo <folder>` makes sample progress, and the `StoreScreenshots` UI test captures each screen from it. The test is skipped unless `DEMO_DATA` is set. From `iOS/`:

```bash
swift run -c release --package-path SudokuKit sudoku-tool demo /tmp/demo
TEST_RUNNER_DEMO_DATA=/tmp/demo xcodebuild test -project Sudoku.xcodeproj -scheme Sudoku \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' \
  -only-testing:SudokuUITests/StoreScreenshots -resultBundlePath /tmp/shots.xcresult
xcrun xcresulttool export attachments --path /tmp/shots.xcresult --output-path /tmp/shots
```

Use a 13-inch iPad for the second set, and a fresh demo folder each time, because the test plays from it.
