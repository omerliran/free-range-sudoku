# App Store listing

Everything App Store Connect asks for. `python3 Store/check.py` checks it against Apple's limits.

## Answers for the forms

| Question | Answer |
|---|---|
| Bundle ID | `com.omerliran.freerange` |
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

Run it on three simulators: iPhone 18 Pro for `iphone-6.3`, iPhone 18 Pro Max for `iphone-6.9`, and a 13-inch iPad for `ipad-13`. App Store Connect asks for the 6.3-inch and iPad sets. Use a fresh demo folder each time, because the test plays from it.

## Remake the header and search images

These are optional, and only show on iOS 27 and iPadOS 27 or later. They have no words in them, so they work in every language. From `iOS/`:

```bash
swift Tools/make-store-art.swift ../Store/artwork
```

Add `guides` to the end, with a different folder, to see Apple's safe areas drawn on top. In App Store Connect they go under Header and Search Results on the version page.
