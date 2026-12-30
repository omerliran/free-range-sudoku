import Foundation
import Testing
@testable import SudokuKit

@Suite struct GameTests {
    func game(_ d: Difficulty = .easy, seed: UInt64 = 1, kind: GameKind = .classic) -> Game {
        Game(puzzle: Generator.puzzle(d, seed: seed), kind: kind)
    }
    func solved(_ g: Game, skip: Int = 0) -> Game {
        var g = g
        for c in (0..<81).filter({ g.cells[$0].digit != g.puzzle.solution[$0] }).dropLast(skip) { g.place(g.puzzle.solution[c], at: c) }
        return g
    }

    @Test func placingAndUndo() {
        var g = game()
        let c = (0..<81).first { !g.isGiven($0) }!, right = g.puzzle.solution[c], wrong = right % 9 + 1
        let given = (0..<81).first { g.isGiven($0) }!
        let before = g.cells
        g.place(5, at: given)
        #expect(g.cells == before && !g.canUndo)
        g.place(wrong, at: c)
        #expect(g.mistakes == 1 && g.isWrong(c))
        #expect(g.remaining(wrong, ignoringWrong: true) == g.remaining(wrong) + 1)
        g.place(right, at: c)
        #expect(g.mistakes == 1 && !g.isWrong(c))
        g.undo(); g.undo()
        #expect(g.cells == before && g.canRedo && !g.canUndo)
        g.redo(); g.redo()
        #expect(g.cells[c].digit == right)
        g.place(right, at: c)
        #expect(g.cells[c].digit == 0, "same digit again clears the cell")
    }

    @Test func notesAreCleanedAndRestored() {
        var g = game()
        g.fillNotes()
        let c = (0..<81).first { !g.isGiven($0) }!, d = g.puzzle.solution[c]
        let noted = Board.peers[c].filter { g.cells[$0].notes.has(d) }
        g.place(d, at: c)
        #expect(noted.allSatisfy { !g.cells[$0].notes.has(d) })
        g.undo()
        #expect(noted.allSatisfy { g.cells[$0].notes.has(d) })
    }

    @Test func finishedBoardIsFrozen() {
        var g = solved(game())
        let done = g.cells
        #expect(g.isSolved)
        let c = (0..<81).first { !g.isGiven($0) }!
        g.erase(c); g.undo(); g.restart(); g.place(1, at: c)
        #expect(g.cells == done)
    }

    @Test(arguments: Difficulty.allCases)
    func hintsAloneSolveThePuzzle(_ d: Difficulty) {
        for seed in 0..<4 as Range<UInt64> {
            for withNotes in [false, true] {
                var g = game(d, seed: seed)
                if withNotes { g.fillNotes() }
                var guardrail = 0
                while !g.isSolved, let h = g.requestHint(), guardrail < 500 { g.accept(h); guardrail += 1 }
                #expect(g.isSolved && g.mistakes == 0)
                #expect(Score(g).total == 0, "no points for letting hints play")
            }
        }
    }

    @Test func hintFlagsMistakesFirst() {
        var g = game()
        let c = (0..<81).first { !g.isGiven($0) }!
        g.place(g.puzzle.solution[c] % 9 + 1, at: c)
        let h = g.requestHint()
        #expect(h == .mistake([c]))
        _ = g.requestHint()
        #expect(g.hints == 1, "same board, same hint, one charge")
        g.accept(h!)
        #expect(g.cells[c].digit == 0)
    }

    @Test func starterExplainsEveryEntry() {
        var g = game(.starter)
        #expect(g.alwaysChecks && g.emptyAtStart == 9)
        for c in (0..<81).filter({ !g.isGiven($0) }) {
            let right = g.puzzle.solution[c], wrong = right % 9 + 1
            let why = g.whyWrong(wrong, at: c)
            #expect(why.clash.map { g.cells[$0].digit == wrong && Board.sees($0, c) } == true)
            g.place(right, at: c)
            #expect(g.whyRight(right, at: c).contains("completes row"))
        }
        #expect(g.isSolved)
    }

    @Test func partialNotesNeverMisleadHints() {
        var g = game(.medium)
        let c = (0..<81).first { !g.isGiven($0) }!
        let plain = g.nextHint()
        g.toggleNote(g.puzzle.solution[c], at: c)
        #expect(g.nextHint() == plain)
    }

    @Test func scoring() {
        var g = solved(game(.easy))
        g.elapsed = 210
        #expect(Score(g).total == 200 + 50 + 50 + 50)
        g.elapsed = 9999
        #expect(Score(g).total == 300)
        #expect(Score(solved(game(kind: .custom))).total == 0)
        #expect(Level(points: 0).number == 1 && Level(points: 249).number == 1)
        #expect(Level(points: 250).number == 2 && Level(points: 750).number == 3)
    }

    @Test func days() {
        #expect(DayKey(year: 1970, month: 1, day: 1).ordinal == 0)
        #expect(DayKey(year: 1970, month: 1, day: 1).weekday == 3)
        #expect(DayKey(year: 2026, month: 12, day: 30).weekday == 2)
        #expect(DayKey("2028-02-29")?.adding(1).description == "2028-03-01")
        #expect(DayKey("2027-02-29") == nil)
        for o in stride(from: -200_000, to: 200_000, by: 37) {
            let k = DayKey(ordinal: o), p = k.ymd
            #expect(DayKey(year: p.year, month: p.month, day: p.day) == k)
        }
        // Late evening in Los Angeles is already tomorrow in UTC.
        let t = Date(timeIntervalSince1970: 1_798_686_000)
        #expect(DayKey(t, timeZone: .gmt) == DayKey(t, timeZone: TimeZone(identifier: "America/Los_Angeles")!).adding(1))
    }
}

@Suite struct ProgressTests {
    let utc = TimeZone.gmt
    func date(_ d: DayKey) -> Date { Date(timeIntervalSince1970: Double(d.ordinal) * 86_400 + 43_200) }
    func finish(_ p: inout Profile, _ kind: GameKind, on day: DayKey, _ d: Difficulty = .beginner, seed: UInt64 = 1) -> [Badge] {
        var g = Game(puzzle: Generator.puzzle(d, seed: seed), kind: kind)
        for c in 0..<81 where !g.isGiven(c) { g.place(g.puzzle.solution[c], at: c) }
        g.elapsed = 1000
        let first = p.finish(g, at: date(day), timeZone: utc)
        #expect(p.finish(g, at: date(day), timeZone: utc).isEmpty, "a game is only counted once")
        return first
    }

    @Test func badgeBoardIsASolvedGrid() {
        #expect(BadgeBoard.solution.isSolved)
        #expect(BadgeBoard.all.count == 81)
        #expect(Set(BadgeBoard.all.map(\.id)).count == 81 && Set(BadgeBoard.all.map(\.name)).count == 81)
        #expect(Set(BadgeBoard.all.map(\.cell)) == Set(0..<81))
        #expect(BadgeBox.allCases.allSatisfy { $0.badges.map(\.tier) == Array(1...9) })
    }

    @Test func firstSolveEarnsBadges() {
        var p = Profile(name: "Test")
        let earned = finish(&p, .classic, on: DayKey(year: 2026, month: 5, day: 1)).map(\.id)
        #expect(Set(earned) == ["solver.1", "flawless.1", "unaided.1"])
        #expect(p.stats.points == 150)
    }

    @Test func streaks() {
        var p = Profile(name: "Test")
        let d = DayKey(year: 2026, month: 2, day: 27)
        for i in 0..<3 { _ = finish(&p, .daily(d.adding(i)), on: d.adding(i)) }
        #expect(p.stats.streak(today: d.adding(2)) == 3)
        #expect(p.stats.streak(today: d.adding(3)) == 3, "today is still open")
        #expect(p.stats.streak(today: d.adding(4)) == 0)
        // Catching up later fills the calendar but not the streak.
        _ = finish(&p, .daily(d.adding(3)), on: d.adding(4))
        #expect(p.stats.dailyDays.count == 4 && p.stats.bestStreak == 3)
        #expect(p.badges["streak.2"] != nil && p.badges["streak.3"] == nil)
    }

    @Test func customPuzzlesDoNotScore() {
        var p = Profile(name: "Test")
        #expect(finish(&p, .custom, on: DayKey(year: 2026, month: 5, day: 1)).map(\.id) == ["explorer.5"])
        #expect(p.stats.points == 0 && p.stats.solved == 0)
    }

    @Test func lessonBadges() {
        var p = Profile(name: "Test")
        #expect(p.finishTutorial().map(\.id) == ["explorer.1"])
        let earned = Technique.allCases.flatMap { p.read($0) }.map(\.id)
        #expect(earned == ["explorer.2", "explorer.3"])
    }
}

@Suite struct StorageTests {
    let root = FileManager.default.temporaryDirectory.appending(path: "sudokukit-\(UUID().uuidString)")

    @Test func roundTrip() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try Storage(root: root)
        var a = Profile(name: "Ada"), b = Profile(name: "Ben")
        a.settings.theme = .arcade
        a.finishTutorial()
        b.settings.sound = false
        try store.save(a); try store.save(b)
        try store.saveIndex(order: [b.id, a.id], active: a.id)
        var g = Game(puzzle: Generator.puzzle(.hard, seed: 5), kind: .daily(DayKey(year: 2026, month: 3, day: 4)))
        g.fillNotes(); g.elapsed = 12.5
        try store.save(g, for: a.id)

        let again = try Storage(root: root).loadProfiles()
        #expect(again.profiles.map(\.name) == ["Ben", "Ada"] && again.active == a.id)
        #expect(again.profiles[1].settings == a.settings && again.profiles[1].tutorialDone)
        let games = store.loadGames(a.id)
        #expect(games["daily-2026-03-04"]?.cells == g.cells && games.count == 1)
        #expect(store.loadGames(b.id).isEmpty, "profiles don't share games")

        let restored = try store.restore(store.backup(a))
        #expect(restored.id != a.id && restored.name == "Ada")
        #expect(store.loadGames(restored.id).count == 1)
        #expect(throws: Storage.BackupError.self) { try store.restore(Data("nope".utf8)) }
    }

    @Test func damagedFilesAreSetAside() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try Storage(root: root)
        let a = Profile(name: "Ada"), b = Profile(name: "Ben")
        try store.save(a); try store.save(b)
        let file = root.appending(path: "profiles/\(a.id.uuidString)/profile.json")
        try Data("{ broken".utf8).write(to: file)
        #expect(store.loadProfiles().profiles.map(\.name) == ["Ben"])
        #expect(FileManager.default.fileExists(atPath: file.appendingPathExtension("damaged").path))
    }

    @Test func settingsSurviveUnknownValues() throws {
        let s = try JSONDecoder().decode(Settings.self, from: Data(#"{"theme":"from-the-future","sound":false}"#.utf8))
        #expect(s.theme == .ink && s.sound == false && s.cleanNotes)
    }
}

@Suite struct ThemeTests {
    @Test(arguments: ThemeID.allCases, [false, true])
    func contrast(_ id: ThemeID, dark: Bool) {
        let p = id.palette(dark: dark)
        for (name, bg) in [("background", p.background), ("card", p.card)] {
            for (n, fg) in [("ink", p.ink), ("soft", p.soft), ("accent", p.accent), ("error", p.error)] {
                #expect(fg.contrast(with: bg) >= 4.5, "\(id) \(dark) \(n) on \(name)")
            }
            #expect(p.success.contrast(with: bg) >= 3, "\(id) \(dark) success on \(name)")
        }
        #expect(p.onAccent.contrast(with: p.accent) >= 4.5)
        // Board digits are large text.
        for (name, bg) in [("board", p.board), ("peer", p.peer), ("same", p.same), ("selected", p.selected), ("hint", p.hintFill), ("hintUnit", p.hintUnit)] {
            #expect(p.ink.contrast(with: bg) >= 4.5, "\(id) \(dark) ink on \(name)")
            #expect(p.accent.contrast(with: bg) >= 3, "\(id) \(dark) accent on \(name): \(p.accent.contrast(with: bg))")
        }
        #expect(p.error.contrast(with: p.errorFill) >= 3, "\(id) \(dark) error on fill")
        #expect(p.soft.contrast(with: p.same) >= 3, "\(id) \(dark) notes")
    }
}
