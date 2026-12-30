/// 81 badges in nine boxes of nine. Together they fill a real solved grid:
/// tier `n` of a box is wherever `n` sits in that box of `BadgeBoard.solution`.
public struct Badge: Hashable, Sendable, Identifiable {
    public var box: BadgeBox
    /// 1...9
    public var tier: Int
    public var name: String
    public var detail: String
    public var target: Int

    public var id: String { "\(box.rawValue).\(tier)" }
    public var cell: Int { Board.units[18 + box.index].first { BadgeBoard.solution[$0] == tier }! }
}

public enum BadgeBox: String, CaseIterable, Sendable, Identifiable {
    case solver, climber, streak, daily, explorer, flawless, unaided, speed, summit

    public var id: String { rawValue }
    public var index: Int { Self.allCases.firstIndex(of: self)! }
    public var name: String {
        switch self {
        case .solver: "Solver"
        case .climber: "Level Up"
        case .streak: "Streak"
        case .daily: "Daily"
        case .explorer: "Explorer"
        case .flawless: "Flawless"
        case .unaided: "On Your Own"
        case .speed: "Quick"
        case .summit: "Summit"
        }
    }
    public var symbol: String {
        switch self {
        case .solver: "checkmark.seal.fill"
        case .climber: "chevron.up.2"
        case .streak: "flame.fill"
        case .daily: "calendar"
        case .explorer: "safari.fill"
        case .flawless: "sparkles"
        case .unaided: "lightbulb.slash.fill"
        case .speed: "timer"
        case .summit: "mountain.2.fill"
        }
    }
    public var badges: [Badge] { BadgeBoard.all.filter { $0.box == self } }
}

public enum BadgeBoard {
    public static let solution = Grid("534678912672195348198342567859761423426853791713924856961537284287419635345286179")!

    public static let all: [Badge] = {
        func count(_ box: BadgeBox, _ targets: [Int], _ names: [String], _ detail: (Int) -> String) -> [Badge] {
            zip(targets, names).enumerated().map { i, t in
                Badge(box: box, tier: i + 1, name: t.1, detail: detail(t.0), target: t.0)
            }
        }
        func list(_ box: BadgeBox, _ items: [(String, String, Int)]) -> [Badge] {
            items.enumerated().map { i, t in Badge(box: box, tier: i + 1, name: t.0, detail: t.1, target: t.2) }
        }
        func s(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? one : "\(n) \(many)" }

        return count(.solver, [1, 5, 10, 25, 50, 100, 250, 500, 1000],
                     ["First Light", "High Five", "Double Digits", "Quarter Century", "Half Century", "Centurion", "Grid Keeper", "Five Hundred Club", "Thousand Boards"]) {
                $0 == 1 ? "Solve your first puzzle" : "Solve \($0) puzzles" }
            + count(.climber, [2, 3, 5, 8, 12, 16, 20, 25, 30],
                    ["Warming Up", "On the Way", "Finding a Rhythm", "Steady Hand", "Sharp Eye", "Deep Thinker", "Grid Whisperer", "Virtuoso", "Living Legend"]) {
                "Reach level \($0)" }
            + count(.streak, [2, 3, 5, 7, 14, 30, 60, 100, 365],
                    ["Back Again", "Three in a Row", "Workweek", "Full Week", "Fortnight", "Monthly Habit", "Two Months Strong", "Hundred Days", "Around the Sun"]) {
                "Solve the daily on its day, \($0) days running" }
            + count(.daily, [1, 5, 10, 20, 30, 60, 100, 200, 365],
                    ["Today's Special", "Regular", "Page Turner", "Collector", "A Month of Dailies", "Calendar Filler", "Daily Hundred", "Almanac", "A Year of Dailies"]) {
                "Solve \(s($0, "a daily puzzle", "daily puzzles"))" }
            + list(.explorer, [
                ("Ready to Play", "Finish the tutorial", 1),
                ("Curious", "Read 3 lessons", 3),
                ("Graduate", "Read every lesson", Technique.allCases.count),
                ("Full Range", "Solve a puzzle at every level", Difficulty.allCases.count),
                ("Bring Your Own", "Solve a puzzle you typed in", 1),
                ("All in Your Head", "Solve Medium or harder without notes", 1),
                ("Never Give Up", "Solve Hard or harder after 5 mistakes", 1),
                ("Triple Header", "Solve 3 puzzles in one day", 3),
                ("Clean Sweep", "Solve every level with no mistakes and no hints", Difficulty.allCases.count),
            ])
            + count(.flawless, [1, 5, 10, 25, 50, 100, 150, 250, 500],
                    ["Spotless", "Clean Hands", "Ten Clean", "Careful", "Exacting", "Precision", "Surgical", "Immaculate", "Perfectionist"]) {
                "Solve \(s($0, "a puzzle", "puzzles")) with no mistakes" }
            + count(.unaided, [1, 5, 10, 25, 50, 100, 150, 250, 500],
                    ["Solo", "Self-Taught", "Independent", "Own Two Feet", "Trailblazer", "Self-Made", "Lone Star", "Iron Will", "Pure Logic"]) {
                "Solve \(s($0, "a puzzle", "puzzles")) with no hints" }
            + list(.speed, Difficulty.allCases.map {
                ("Brisk \($0.name)", "Solve \($0.name) in under \($0.parSeconds / 60) minutes, no hints", 1)
            } + [
                ("Picking Up Pace", "Beat the target time 25 times", 25),
                ("Lightning", "Solve Hard or harder in a third of the target time", 1),
            ])
            + list(.summit, [
                ("Foothills", "Solve a Hard puzzle", 1),
                ("Ridge Line", "Solve an Expert puzzle", 1),
                ("First Ascent", "Solve a Master puzzle", 1),
                ("Climber", "Solve 10 puzzles at Hard or above", 10),
                ("Mountaineer", "Solve 10 puzzles at Expert or above", 10),
                ("High Camp", "Solve 10 Master puzzles", 10),
                ("Thin Air", "Solve 50 puzzles at Hard or above", 50),
                ("Above the Clouds", "Solve 50 puzzles at Expert or above", 50),
                ("Summit", "Solve 100 Master puzzles", 100),
            ])
    }()

    public static func badge(at cell: Int) -> Badge { all.first { $0.cell == cell }! }

    /// Progress toward a badge, capped at its target.
    public static func progress(_ badge: Badge, stats: Stats, tutorialDone: Bool, lessonsRead: Int) -> Int {
        let r = stats.ranked
        let t = badge.tier
        let value: Int = switch badge.box {
        case .solver: stats.solved
        case .climber: stats.level.number
        case .streak: stats.bestStreak
        case .daily: stats.dailyDays.count
        case .flawless: stats.flawless
        case .unaided: stats.unaided
        case .explorer:
            switch t {
            case 1: tutorialDone ? 1 : 0
            case 2, 3: lessonsRead
            case 4: Set(r.map(\.difficulty)).count
            case 5: stats.customSolved
            case 6: r.contains { $0.difficulty >= .medium && !$0.usedNotes && $0.revealed == 0 } ? 1 : 0
            case 7: r.contains { $0.difficulty >= .hard && $0.mistakes >= 5 } ? 1 : 0
            case 8: stats.mostInOneDay
            default: Set(r.filter { $0.isFlawless && $0.isUnaided }.map(\.difficulty)).count
            }
        case .speed:
            switch t {
            case 1...7: stats.row(Difficulty.allCases[t - 1]).underPar
            case 8: stats.underPar
            default: r.contains { $0.difficulty >= .hard && $0.beatPar && $0.elapsed * 3 < Double($0.difficulty.parSeconds) } ? 1 : 0
            }
        case .summit:
            {
                let hard = stats.row(.hard).solved, expert = stats.row(.expert).solved, master = stats.row(.master).solved
                return switch t {
                case 1: hard
                case 2: expert
                case 3, 6, 9: master
                case 4, 7: hard + expert + master
                default: expert + master
                }
            }()
        }
        return min(value, badge.target)
    }
}
