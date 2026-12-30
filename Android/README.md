# Android

Not started. The plan is a native Kotlin and Compose app that behaves the same as the iOS one.

1. Port `iOS/SudokuKit` to a plain Kotlin module. It has no UI and uses only basic Foundation types.
2. Load `shared/puzzle-vectors.json` in a test and match every puzzle. This proves the random numbers, generator, solver and daily puzzle agree with iOS.
3. Port the tests in `iOS/SudokuKit/Tests`.
4. Build the screens. Theme colors come from `Theme.swift`.

Watch for unsigned 64-bit math in `SplitMix64` and `stableHash`: use `ULong`, including for the remainder in `below`.
