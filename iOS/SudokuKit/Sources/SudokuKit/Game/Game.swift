import Foundation

public struct CellState: Hashable, Sendable, Codable {
    public var digit = 0
    public var notes = DigitSet()
    public init(digit: Int = 0, notes: DigitSet = []) { self.digit = digit; self.notes = notes }
}

public enum GameKind: Hashable, Sendable, Codable {
    case classic, daily(DayKey), custom

    public var day: DayKey? { if case .daily(let d) = self { d } else { nil } }
}

public enum Hint: Hashable, Sendable {
    /// These cells hold a wrong digit. Nothing else is worth hinting until they're fixed.
    case mistake([Int])
    case step(Step)
    /// The known techniques are stuck (only possible with typed-in puzzles).
    case reveal(Mark)
}

/// One puzzle being played. All rules live here; the UI only sends actions.
public struct Game: Sendable, Codable, Identifiable {
    struct Change: Codable, Sendable { var cell: Int, before: CellState, after: CellState }

    public private(set) var id = UUID()
    public let puzzle: Puzzle
    public let kind: GameKind
    public private(set) var cells: [CellState]
    public var elapsed: Double = 0
    public private(set) var mistakes = 0
    public private(set) var hints = 0
    public private(set) var revealed = 0
    public private(set) var usedNotes = false
    /// Candidates ruled out by hints the player has accepted.
    private var excluded = [DigitSet](repeating: [], count: 81)
    private var undoStack: [[Change]] = []
    private var redoStack: [[Change]] = []
    private var lastHintBoard = ""

    public init(puzzle: Puzzle, kind: GameKind) {
        self.puzzle = puzzle
        self.kind = kind
        cells = puzzle.clues.cells.map { CellState(digit: Int($0)) }
    }

    // MARK: Reading

    /// Name of the save slot. One unfinished game is kept per slot.
    public var slot: String { Self.slot(kind, puzzle.difficulty) }
    public static func slot(_ kind: GameKind, _ difficulty: Difficulty) -> String {
        switch kind {
        case .classic: "classic-\(difficulty.rawValue)"
        case .daily(let day): "daily-\(day)"
        case .custom: "custom"
        }
    }

    public var grid: Grid { Grid(cells: cells.map { UInt8($0.digit) })! }
    public func isGiven(_ c: Int) -> Bool { puzzle.clues[c] != 0 }
    public func isWrong(_ c: Int) -> Bool { cells[c].digit != 0 && cells[c].digit != puzzle.solution[c] }
    public var isFull: Bool { !cells.contains { $0.digit == 0 } }
    public var isSolved: Bool { (0..<81).allSatisfy { cells[$0].digit == puzzle.solution[$0] } }
    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var emptyAtStart: Int { 81 - puzzle.clues.clueCount }
    public var progress: Double {
        Double(cells.indices.count { !isGiven($0) && cells[$0].digit != 0 }) / Double(max(1, emptyAtStart))
    }
    public var isStarted: Bool { canUndo || progress > 0 || hints > 0 }
    /// How many of a digit are still to be placed. Leave wrong entries out only when the player
    /// can already see they're wrong, or the count would give them away.
    public func remaining(_ digit: Int, ignoringWrong: Bool = false) -> Int {
        9 - (0..<81).count { cells[$0].digit == digit && !(ignoringWrong && isWrong($0)) }
    }

    var hasValidHistory: Bool {
        excluded.count == 81 && (undoStack + redoStack).joined().allSatisfy {
            (0..<81).contains($0.cell) && !isGiven($0.cell)
                && (0...9).contains($0.before.digit) && (0...9).contains($0.after.digit)
        }
    }

    // MARK: Playing

    /// Puts a digit in a cell. Entering the digit already there clears it.
    /// Returns the units this move finished correctly.
    @discardableResult
    public mutating func place(_ digit: Int, at cell: Int, cleanNotes: Bool = true) -> [Unit] {
        guard !isSolved, !isGiven(cell), (1...9).contains(digit) else { return [] }
        if cells[cell].digit == digit { erase(cell); return [] }
        if digit != puzzle.solution[cell] { mistakes += 1 }
        commit(placement(digit, at: cell, cleanNotes: cleanNotes))
        return Board.units(of: cell).filter { $0.cells.allSatisfy { cells[$0].digit == puzzle.solution[$0] } }
    }

    private func placement(_ digit: Int, at cell: Int, cleanNotes: Bool) -> [Change] {
        var changes = [Change(cell: cell, before: cells[cell], after: CellState(digit: digit))]
        if cleanNotes {
            for p in Board.peers[cell] where cells[p].notes.has(digit) {
                var after = cells[p]
                after.notes.remove(digit)
                changes.append(Change(cell: p, before: cells[p], after: after))
            }
        }
        return changes
    }

    public mutating func toggleNote(_ digit: Int, at cell: Int) {
        guard !isSolved, cells[cell].digit == 0, (1...9).contains(digit) else { return }
        usedNotes = true
        var after = cells[cell]
        after.notes.toggle(digit)
        commit([Change(cell: cell, before: cells[cell], after: after)])
    }

    public mutating func erase(_ cell: Int) {
        guard !isSolved, !isGiven(cell), cells[cell] != CellState() else { return }
        commit([Change(cell: cell, before: cells[cell], after: CellState())])
    }

    /// Writes every possible digit into every empty cell.
    public mutating func fillNotes() {
        guard !isSolved else { return }
        usedNotes = true
        let g = grid
        commit((0..<81).compactMap { c in
            guard cells[c].digit == 0 else { return nil }
            let notes = g.candidates(at: c).subtracting(excluded[c])
            return notes == cells[c].notes ? nil : Change(cell: c, before: cells[c], after: CellState(notes: notes))
        })
    }

    public mutating func undo() {
        guard !isSolved, let changes = undoStack.popLast() else { return }
        for ch in changes { cells[ch.cell] = ch.before }
        redoStack.append(changes)
    }

    public mutating func redo() {
        guard !isSolved, let changes = redoStack.popLast() else { return }
        for ch in changes { cells[ch.cell] = ch.after }
        undoStack.append(changes)
    }

    /// Clears the board but keeps the clock, mistakes and hints, so a restart can't launder a score.
    public mutating func restart() {
        guard !isSolved else { return }
        cells = puzzle.clues.cells.map { CellState(digit: Int($0)) }
        undoStack = []; redoStack = []
    }

    private mutating func commit(_ changes: [Change]) {
        guard !changes.isEmpty else { return }
        for ch in changes { cells[ch.cell] = ch.after }
        undoStack.append(changes)
        redoStack = []
    }

    // MARK: Feedback

    /// Starter puzzles always say right or wrong, whatever the settings are.
    public var alwaysChecks: Bool { puzzle.difficulty == .starter }

    /// Why a digit can't go in a cell, pointing at the clash if there is one.
    public func whyWrong(_ digit: Int, at cell: Int) -> (text: String, clash: Int?) {
        for u in Board.units(of: cell) {
            if let c = u.cells.first(where: { $0 != cell && cells[$0].digit == digit }) {
                return ("Not \(digit). There's already one in \(u.name).", c)
            }
        }
        return ("Not \(digit). It belongs somewhere else.", nil)
    }

    /// What a correct digit just completed.
    public func whyRight(_ digit: Int, at cell: Int) -> String {
        let done = Board.units(of: cell).first { $0.cells.allSatisfy { cells[$0].digit == puzzle.solution[$0] } }
        return done.map { "Correct! \(digit) completes \($0.name)." } ?? "Correct!"
    }

    // MARK: Hints

    /// Finds the easiest next move for this exact board. Asking twice without moving costs one hint.
    public mutating func requestHint() -> Hint? {
        guard !isSolved else { return nil }
        let board = grid.string
        if board != lastHintBoard { hints += 1; lastHintBoard = board }
        return nextHint()
    }

    public func nextHint() -> Hint? {
        let wrong = (0..<81).filter(isWrong)
        if !wrong.isEmpty { return .mistake(wrong) }
        guard !isFull else { return nil }
        var out = excluded
        // If the player keeps complete, correct notes, build on eliminations they made themselves.
        // Partial notes are left alone: a missing note there may only mean "not written yet".
        let open = (0..<81).filter { cells[$0].digit == 0 }
        if open.allSatisfy({ cells[$0].notes.has(puzzle.solution[$0]) }) && open.contains(where: { cells[$0].notes.count > 1 }) {
            for c in open { out[c].formUnion(DigitSet.all.subtracting(cells[c].notes)) }
        }
        if let step = LogicSolver(grid, excluded: out).nextStep() { return .step(step) }
        let c = open.min { grid.candidates(at: $0).count < grid.candidates(at: $1).count }!
        return .reveal(Mark(c, puzzle.solution[c]))
    }

    /// Does what the hint says. Digits placed this way earn no points.
    @discardableResult
    public mutating func accept(_ hint: Hint, cleanNotes: Bool = true) -> [Unit] {
        guard !isSolved else { return [] }
        switch hint {
        case .mistake(let wrong):
            commit(wrong.map { Change(cell: $0, before: cells[$0], after: CellState()) })
            return []
        case .reveal(let mark):
            return reveal([mark], cleanNotes)
        case .step(let step):
            for m in step.eliminations { excluded[m.cell].insert(m.digit) }
            commit(Dictionary(grouping: step.eliminations, by: \.cell).sorted { $0.key < $1.key }.compactMap { cell, marks in
                var after = cells[cell]
                for m in marks { after.notes.remove(m.digit) }
                return after == cells[cell] ? nil : Change(cell: cell, before: cells[cell], after: after)
            })
            return reveal(step.placements, cleanNotes)
        }
    }

    /// True if accepting would visibly change the player's notes.
    public func hintTouchesNotes(_ step: Step) -> Bool {
        step.eliminations.contains { cells[$0.cell].notes.has($0.digit) }
    }

    private mutating func reveal(_ marks: [Mark], _ cleanNotes: Bool) -> [Unit] {
        marks.flatMap { m -> [Unit] in
            revealed += 1
            commit(placement(m.digit, at: m.cell, cleanNotes: cleanNotes))
            return Board.units(of: m.cell).filter { $0.cells.allSatisfy { cells[$0].digit == puzzle.solution[$0] } }
        }
    }
}
