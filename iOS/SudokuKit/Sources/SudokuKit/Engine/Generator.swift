public struct Puzzle: Hashable, Sendable, Codable {
    public var clues: Grid
    public var solution: Grid
    public var difficulty: Difficulty

    public init(clues: Grid, solution: Grid, difficulty: Difficulty) {
        self.clues = clues; self.solution = solution; self.difficulty = difficulty
    }
}

/// Makes puzzles that have one answer and can be finished by logic alone.
/// The result depends only on the seed and difficulty.
public enum Generator {
    public static func puzzle(_ difficulty: Difficulty, seed: UInt64) -> Puzzle {
        var rng = SplitMix64(seed: seed)
        while true {
            if let p = attempt(difficulty, &rng) { return p }
        }
    }

    /// Fewest clues to leave on the board. Harder levels dig as deep as they can.
    private static func clueFloor(_ d: Difficulty) -> Int { [72, 42, 36, 30, 26, 0, 0][d.level] }

    static func attempt(_ difficulty: Difficulty, _ rng: inout SplitMix64) -> Puzzle? {
        let solution = fullGrid(&rng)
        if difficulty == .starter { return starter(solution, &rng) }
        var grid = solution
        let floor = clueFloor(difficulty)
        // Clues come out in half-turn pairs, which gives the classic symmetrical look.
        for c in rng.shuffled(Array(0...40)) {
            let pair = c == 40 ? [40] : [c, 80 - c]
            if grid.clueCount - pair.count < floor { continue }
            let before = grid
            for p in pair { grid[p] = 0 }
            if !BruteForce.hasUniqueSolution(grid) { grid = before; continue }
            // For gentle levels, never remove a clue that would demand a harder technique.
            if difficulty <= .easy, LogicSolver.rate(grid, ceiling: difficulty) == nil { grid = before }
        }
        guard let rating = LogicSolver.rate(grid, ceiling: difficulty), rating.difficulty == difficulty else { return nil }
        return Puzzle(clues: grid, solution: solution, difficulty: difficulty)
    }

    /// Exactly one blank in every row, column and box, so each blank can be read straight off.
    /// Any digit of a solved grid has that spread, so borrow one from a second grid.
    private static func starter(_ solution: Grid, _ rng: inout SplitMix64) -> Puzzle? {
        let mask = fullGrid(&rng)
        var clues = solution
        for c in 0..<81 where mask[c] == 1 { clues[c] = 0 }
        // Asking for the same few digits over and over would be dull.
        let missing = Set((0..<81).filter { clues[$0] == 0 }.map { solution[$0] })
        guard missing.count >= 5 else { return nil }
        return Puzzle(clues: clues, solution: solution, difficulty: .starter)
    }

    static func fullGrid(_ rng: inout SplitMix64) -> Grid {
        var grid = Grid()
        func fill(_ rng: inout SplitMix64) -> Bool {
            var best = -1, bestSet = DigitSet(), bestCount = 10
            for c in 0..<81 where grid[c] == 0 {
                let s = grid.candidates(at: c)
                if s.count < bestCount { best = c; bestSet = s; bestCount = s.count; if s.count <= 1 { break } }
            }
            if best < 0 { return true }
            for d in rng.shuffled(bestSet.digits) {
                grid[best] = d
                if fill(&rng) { return true }
            }
            grid[best] = 0
            return false
        }
        // Seed the three diagonal boxes at random so grids are well spread.
        for b in [0, 4, 8] {
            for (c, d) in zip(Board.units[18 + b], rng.shuffled(Array(1...9))) { grid[c] = d }
        }
        _ = fill(&rng)
        return grid
    }

    /// Checks a puzzle someone typed in.
    public enum ImportError: Error, Equatable { case conflict, noSolution, manySolutions }

    public static func importPuzzle(_ clues: Grid) -> Result<Puzzle, ImportError> {
        guard clues.conflicts.isEmpty else { return .failure(.conflict) }
        // 17 is the proven minimum; below it, counting would only waste time.
        guard clues.clueCount >= 17 else { return .failure(.manySolutions) }
        switch BruteForce.countSolutions(clues) {
        case 0: return .failure(.noSolution)
        case 1: break
        default: return .failure(.manySolutions)
        }
        let rating = LogicSolver.rate(clues)
        return .success(Puzzle(clues: clues, solution: BruteForce.solve(clues)!, difficulty: rating?.difficulty ?? .master))
    }
}
