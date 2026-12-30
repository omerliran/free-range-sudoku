# Free Range Sudoku

A free, open source sudoku game for iPhone and iPad. No ads, no purchases, no account, no tracking, and no internet connection needed. Android is planned.

## What's in it

- Seven levels, from Starter (one number missing from each row, column and box) to Master (coloring and long chains)
- Unlimited puzzles made on the device. Each has one answer and can be solved by logic, never by guessing
- Hints that nudge first, then explain, and link to a lesson on the technique
- A short hands-on tutorial that can be skipped, and 16 lessons on real positions
- A daily puzzle, the same for everyone, worked out from the date with no server
- Points, levels, streaks, and 81 badges that fill in a real sudoku board as you earn them
- Eight themes, each in light and dark
- Any number of players on one device, each with their own games, badges and settings, plus backup and restore
- Notes, auto-notes, undo and redo, mistake checking you can turn off, number-first entry, typed-in puzzles, and keyboard support

Mistakes never end a game, hints are unlimited, and nothing nags you to come back.

## Build it

You need a recent Xcode. Open `iOS/Sudoku.xcodeproj`, choose a simulator and run. There are no third-party dependencies.

To run on your own device, create `iOS/Config/Local.xcconfig` with your team ID and an app ID of your own:

```
DEVELOPMENT_TEAM = YOURTEAMID
PRODUCT_BUNDLE_IDENTIFIER = com.yourname.sudoku
```

## Test it

The rules, solver, scoring, storage and theme contrast are tested without a simulator:

```bash
cd iOS/SudokuKit && swift test -c release -Xswiftc -enable-testing
```

The UI tests play the tutorial and whole games:

```bash
xcodebuild test -project iOS/Sudoku.xcodeproj -scheme Sudoku -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Where things are

| Folder | What it holds |
|---|---|
| `iOS/SudokuKit` | Everything that isn't UI: generator, solver, hints, game rules, badges, saving, theme colors |
| `iOS/App` | The SwiftUI app |
| `iOS/UITests` | Tests that play the app |
| `shared` | Test data every platform must match |
| `Android` | Notes for the Android version |

`sudoku-tool`, in SudokuKit, benchmarks the generator, audits the solver and rebuilds the generated files.

## Contributing

Please keep to the promises above: no ads, accounts, tracking, network calls or nagging.

Changing the generator or solver can change which puzzle a date produces. The `sharedVectors` test fails when that happens. Don't regenerate `shared/puzzle-vectors.json` just to make it pass, because players would see a different daily puzzle from each other.

## License

[MIT](LICENSE)
