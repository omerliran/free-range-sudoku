import Foundation

public struct Score: Hashable, Sendable {
    public struct Line: Hashable, Sendable, Identifiable {
        public var label: String
        public var points: Int
        public var id: String { label }
    }
    public var lines: [Line]
    public var total: Int { lines.reduce(0) { $0 + $1.points } }

    /// Bonuses only ever add. A mistake or a hint skips a bonus and nothing else.
    public init(_ game: Game) {
        guard game.kind != .custom else { lines = []; return }
        // Digits placed by hints don't earn points.
        let share = 1 - Double(min(game.revealed, game.emptyAtStart)) / Double(max(1, game.emptyAtStart))
        let base = Double(game.puzzle.difficulty.basePoints) * share
        let par = Double(game.puzzle.difficulty.parSeconds)
        func round5(_ x: Double) -> Int { Int((x / 5).rounded()) * 5 }
        var out = [Line(label: "\(game.puzzle.difficulty.name) puzzle", points: round5(base))]
        if game.mistakes == 0 { out.append(Line(label: "No mistakes", points: round5(base * 0.25))) }
        if game.hints == 0 { out.append(Line(label: "No hints", points: round5(base * 0.25))) }
        if game.elapsed < par { out.append(Line(label: "Speed", points: round5(base * 0.5 * (1 - game.elapsed / par)))) }
        if game.kind.day != nil { out.append(Line(label: "Daily", points: round5(base * 0.2))) }
        lines = out.filter { $0.points > 0 }
    }
}

public struct GameRecord: Hashable, Sendable, Codable, Identifiable {
    public var id: UUID
    public var difficulty: Difficulty
    public var kind: GameKind
    public var finishedAt: Date
    /// The local day it was finished, fixed at that moment so travel can't rewrite a streak.
    public var finishedDay: DayKey
    public var elapsed: Double
    public var mistakes: Int
    public var hints: Int
    public var revealed: Int
    public var usedNotes: Bool
    public var points: Int

    public init(_ game: Game, at date: Date = .now, timeZone: TimeZone = .current) {
        id = game.id
        difficulty = game.puzzle.difficulty
        kind = game.kind
        finishedAt = date
        finishedDay = DayKey(date, timeZone: timeZone)
        elapsed = game.elapsed
        mistakes = game.mistakes
        hints = game.hints
        revealed = game.revealed
        usedNotes = game.usedNotes
        points = Score(game).total
    }

    public var isFlawless: Bool { mistakes == 0 && revealed == 0 }
    public var isUnaided: Bool { hints == 0 }
    public var beatPar: Bool { isUnaided && elapsed < Double(difficulty.parSeconds) }
}

/// Level 2 takes 250 points, and each level after that takes 250 more than the last.
public struct Level: Hashable, Sendable {
    public var number: Int
    public var pointsIntoLevel: Int
    public var pointsForNext: Int
    public var fraction: Double { Double(pointsIntoLevel) / Double(pointsForNext) }

    public static func threshold(_ level: Int) -> Int { 250 * level * (level - 1) / 2 }

    public init(points: Int) {
        var n = 1
        while Self.threshold(n + 1) <= points { n += 1 }
        number = n
        pointsIntoLevel = points - Self.threshold(n)
        pointsForNext = Self.threshold(n + 1) - Self.threshold(n)
    }
}

/// Everything shown on the stats screen, worked out from the list of finished games.
public struct Stats: Sendable {
    public struct Row: Sendable {
        public var solved = 0, flawless = 0, unaided = 0, underPar = 0
        public var best: Double?
        public var totalTime = 0.0
        public var average: Double? { solved == 0 ? nil : totalTime / Double(solved) }
    }

    public private(set) var byDifficulty: [Difficulty: Row] = [:]
    public private(set) var points = 0
    public private(set) var dailyDays = Set<DayKey>()
    public private(set) var streakDays = Set<DayKey>()
    public private(set) var bestStreak = 0
    public private(set) var customSolved = 0
    public private(set) var mostInOneDay = 0
    /// Games that count for points; typed-in puzzles are tallied apart.
    public let ranked: [GameRecord]

    public init(_ records: [GameRecord]) {
        ranked = records.filter { $0.kind != .custom }
        customSolved = records.count - ranked.count
        var perDay: [DayKey: Int] = [:]
        for r in ranked {
            var row = byDifficulty[r.difficulty] ?? Row()
            row.solved += 1
            row.totalTime += r.elapsed
            if r.isFlawless { row.flawless += 1 }
            if r.isUnaided { row.unaided += 1; row.best = min(row.best ?? .infinity, r.elapsed) }
            if r.beatPar { row.underPar += 1 }
            byDifficulty[r.difficulty] = row
            points += r.points
            perDay[r.finishedDay, default: 0] += 1
            if let day = r.kind.day {
                dailyDays.insert(day)
                if day == r.finishedDay { streakDays.insert(day) }
            }
        }
        mostInOneDay = perDay.values.max() ?? 0
        var run = 0, last: DayKey?
        for d in streakDays.sorted() {
            run = last.map { $0.adding(1) == d } == true ? run + 1 : 1
            bestStreak = max(bestStreak, run)
            last = d
        }
    }

    public func row(_ d: Difficulty) -> Row { byDifficulty[d] ?? Row() }
    public var solved: Int { ranked.count }
    public var flawless: Int { byDifficulty.values.reduce(0) { $0 + $1.flawless } }
    public var unaided: Int { byDifficulty.values.reduce(0) { $0 + $1.unaided } }
    public var underPar: Int { byDifficulty.values.reduce(0) { $0 + $1.underPar } }
    public var totalTime: Double { byDifficulty.values.reduce(0) { $0 + $1.totalTime } }
    public var level: Level { Level(points: points) }

    /// Consecutive dailies solved on their own day. Today still being open doesn't break it.
    public func streak(today: DayKey) -> Int {
        var d = streakDays.contains(today) ? today : today.adding(-1)
        var n = 0
        while streakDays.contains(d) { n += 1; d = d.adding(-1) }
        return n
    }
}
