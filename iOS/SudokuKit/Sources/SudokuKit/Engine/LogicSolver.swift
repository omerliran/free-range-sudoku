public struct Mark: Hashable, Sendable, Codable {
    public var cell: Int
    public var digit: Int
    public init(_ cell: Int, _ digit: Int) { self.cell = cell; self.digit = digit }
}

/// One deduction: what it proves, and enough detail to draw and explain it.
public struct Step: Hashable, Sendable, Codable {
    public var technique: Technique
    public var placements: [Mark] = []
    public var eliminations: [Mark] = []
    /// Cells that form the pattern.
    public var pattern: [Int] = []
    /// A second group inside the pattern (the other color, or the pincers).
    public var secondary: [Int] = []
    public var units: [Unit] = []
    public var digits: [Int] = []
    public var nudge: String
    public var explanation: String
}

/// Solves the way a person does. Used for grading, hints and lessons.
public struct LogicSolver: Sendable {
    public private(set) var grid: Grid
    public private(set) var cands: [DigitSet]

    /// `excluded` holds candidates already ruled out by earlier deductions.
    public init(_ grid: Grid, excluded: [DigitSet]? = nil) {
        self.grid = grid
        cands = (0..<81).map { grid.candidates(at: $0) }
        if let excluded { for c in 0..<81 { cands[c].subtract(excluded[c]) } }
    }

    public mutating func apply(_ step: Step) {
        for m in step.eliminations { cands[m.cell].remove(m.digit) }
        for m in step.placements {
            grid[m.cell] = m.digit
            cands[m.cell] = []
            for p in Board.peers[m.cell] { cands[p].remove(m.digit) }
        }
    }

    public struct Rating: Sendable, Equatable {
        public var hardest: Technique
        public var counts: [Technique: Int]
        public var difficulty: Difficulty { hardest.difficulty }
    }

    /// Solves with logic alone. Returns nil if the known techniques are not enough,
    /// or as soon as something harder than `ceiling` is needed.
    public static func rate(_ grid: Grid, ceiling: Difficulty = .master) -> Rating? {
        var s = LogicSolver(grid)
        var counts: [Technique: Int] = [:]
        var hardest = Technique.lastCell
        while !s.grid.isFull {
            guard let step = s.nextStep(), step.technique.difficulty <= ceiling else { return nil }
            counts[step.technique, default: 0] += 1
            if step.technique.rank > hardest.rank { hardest = step.technique }
            s.apply(step)
        }
        return s.grid.isSolved ? Rating(hardest: hardest, counts: counts) : nil
    }

    /// The easiest available deduction.
    public func nextStep() -> Step? {
        for t in Technique.allCases { if let s = find(t) { return s } }
        return nil
    }

    public func find(_ technique: Technique) -> Step? {
        switch technique {
        case .lastCell: lastCell()
        case .hiddenSingle: hiddenSingle()
        case .nakedSingle: nakedSingle()
        case .pointing: pointing()
        case .claiming: claiming()
        case .nakedPair: nakedSet(2)
        case .hiddenPair: hiddenSet(2)
        case .nakedTriple: nakedSet(3)
        case .hiddenTriple: hiddenSet(3)
        case .nakedQuad: nakedSet(4)
        case .xWing: fish(2)
        case .xyWing: xyWing()
        case .swordfish: fish(3)
        case .xyzWing: xyzWing()
        case .coloring: coloring()
        case .xyChain: xyChain()
        }
    }

    // MARK: Singles

    private func lastCell() -> Step? {
        for (i, unit) in Board.units.enumerated() {
            var empty = -1, n = 0
            for c in unit where grid[c] == 0 { empty = c; n += 1 }
            guard n == 1, cands[empty].count == 1 else { continue }
            let d = cands[empty].first, u = Unit(index: i)
            return Step(technique: .lastCell, placements: [Mark(empty, d)], pattern: [empty], units: [u], digits: [d],
                        nudge: "One unit is almost full. Look at \(u.name).",
                        explanation: "\(u.name.sentence) has one empty cell left, and the only digit missing is \(d).")
        }
        return nil
    }

    private func hiddenSingle() -> Step? {
        // Boxes first: they are the easiest to scan by eye.
        for i in Array(18..<27) + Array(0..<18) {
            for d in 1...9 {
                var spot = -1, n = 0
                for c in Board.units[i] where cands[c].has(d) { spot = c; n += 1; if n > 1 { break } }
                guard n == 1 else { continue }
                let u = Unit(index: i)
                return Step(technique: .hiddenSingle, placements: [Mark(spot, d)], pattern: [spot], units: [u], digits: [d],
                            nudge: "Try finding a home for \(d) in \(u.name).",
                            explanation: "In \(u.name), every other empty cell is ruled out for \(d). It can only go in \(Board.name(spot)).")
            }
        }
        return nil
    }

    private func nakedSingle() -> Step? {
        for c in 0..<81 where cands[c].count == 1 {
            let d = cands[c].first
            return Step(technique: .nakedSingle, placements: [Mark(c, d)], pattern: [c], units: Board.units(of: c), digits: [d],
                        nudge: "One cell in \(Unit.box(Board.box(c)).name) has a single digit left. Can you spot it?",
                        explanation: "Every other digit is already ruled out for \(Board.name(c)). Only \(d) is left.")
        }
        return nil
    }

    // MARK: Box and line

    private func pointing() -> Step? {
        for b in 0..<9 {
            for d in 1...9 {
                let spots = Board.units[18 + b].filter { cands[$0].has(d) }
                guard spots.count >= 2 else { continue }
                for line in sharedLines(spots) {
                    let out = line.cells.filter { cands[$0].has(d) && Board.box($0) != b }.map { Mark($0, d) }
                    guard !out.isEmpty else { continue }
                    let box = Unit.box(b)
                    return Step(technique: .pointing, eliminations: out, pattern: spots, units: [box, line], digits: [d],
                                nudge: "Where can \(d) go in \(box.name)? Notice how those cells line up.",
                                explanation: "In \(box.name), \(d) only fits on \(line.name). So \(d) can't be anywhere else on \(line.name).")
                }
            }
        }
        return nil
    }

    private func claiming() -> Step? {
        for i in 0..<18 {
            for d in 1...9 {
                let spots = Board.units[i].filter { cands[$0].has(d) }
                guard spots.count >= 2, spots.count <= 3 else { continue }
                let b = Board.box(spots[0])
                guard spots.allSatisfy({ Board.box($0) == b }) else { continue }
                let out = Board.units[18 + b].filter { cands[$0].has(d) && !spots.contains($0) }.map { Mark($0, d) }
                guard !out.isEmpty else { continue }
                let line = Unit(index: i), box = Unit.box(b)
                return Step(technique: .claiming, eliminations: out, pattern: spots, units: [line, box], digits: [d],
                            nudge: "Where can \(d) go on \(line.name)? All of its places share a box.",
                            explanation: "On \(line.name), \(d) only fits inside \(box.name). So \(d) can't be anywhere else in that box.")
            }
        }
        return nil
    }

    private func sharedLines(_ cells: [Int]) -> [Unit] {
        var out: [Unit] = []
        if cells.allSatisfy({ Board.row($0) == Board.row(cells[0]) }) { out.append(.row(Board.row(cells[0]))) }
        if cells.allSatisfy({ Board.column($0) == Board.column(cells[0]) }) { out.append(.column(Board.column(cells[0]))) }
        return out
    }

    // MARK: Subsets

    private func nakedSet(_ n: Int) -> Step? {
        for (i, unit) in Board.units.enumerated() {
            let open = unit.filter { cands[$0].count >= 2 && cands[$0].count <= n }
            guard open.count >= n else { continue }
            var hit: Step?
            forEachCombination(open, n) { combo in
                let union = combo.reduce(into: DigitSet()) { $0.formUnion(cands[$1]) }
                guard union.count == n else { return false }
                var out: [Mark] = []
                for c in unit where !combo.contains(c) {
                    for d in cands[c].intersection(union).digits { out.append(Mark(c, d)) }
                }
                guard !out.isEmpty else { return false }
                let u = Unit(index: i), t: Technique = n == 2 ? .nakedPair : n == 3 ? .nakedTriple : .nakedQuad
                hit = Step(technique: t, eliminations: out, pattern: combo, units: [u], digits: union.digits,
                           nudge: "In \(u.name), \(n.word) cells share the same \(n.word) digits.",
                           explanation: "These \(n.word) cells in \(u.name) can only hold \(union.digits.list). They will use up all \(n.word), so no other cell in \(u.name) can have them.")
                return true
            }
            if let hit { return hit }
        }
        return nil
    }

    private func hiddenSet(_ n: Int) -> Step? {
        for (i, unit) in Board.units.enumerated() {
            var spots = [[Int]](repeating: [], count: 10)
            for c in unit { for d in cands[c].digits { spots[d].append(c) } }
            let open = (1...9).filter { spots[$0].count >= 2 && spots[$0].count <= n }
            guard open.count >= n else { continue }
            var hit: Step?
            forEachCombination(open, n) { digits in
                let cells = Set(digits.flatMap { spots[$0] }).sorted()
                guard cells.count == n else { return false }
                let keep = DigitSet(digits: digits)
                let out = cells.flatMap { c in cands[c].subtracting(keep).digits.map { Mark(c, $0) } }
                guard !out.isEmpty else { return false }
                let u = Unit(index: i)
                hit = Step(technique: n == 2 ? .hiddenPair : .hiddenTriple, eliminations: out, pattern: cells, units: [u], digits: digits,
                           nudge: "In \(u.name), look at where \(digits.list) can go.",
                           explanation: "In \(u.name), \(digits.list) only fit in these \(n.word) cells. That leaves no room there for any other digit.")
                return true
            }
            if let hit { return hit }
        }
        return nil
    }

    // MARK: Fish

    private func fish(_ n: Int) -> Step? {
        for d in 1...9 {
            for base in [0, 9] {
                let cover = 9 - base
                let lines = (0..<9).filter { l in
                    let k = Board.units[base + l].count { cands[$0].has(d) }
                    return k >= 2 && k <= n
                }
                guard lines.count >= n else { continue }
                var hit: Step?
                forEachCombination(lines, n) { combo in
                    let cells = combo.flatMap { Board.units[base + $0].filter { cands[$0].has(d) } }
                    let cross = Set(cells.map { base == 0 ? Board.column($0) : Board.row($0) }).sorted()
                    guard cross.count == n else { return false }
                    let out = cross.flatMap { Board.units[cover + $0] }
                        .filter { cands[$0].has(d) && !cells.contains($0) }.map { Mark($0, d) }
                    guard !out.isEmpty else { return false }
                    let bases = combo.map { "\($0 + 1)" }.list, covers = cross.map { "\($0 + 1)" }.list
                    let (b, c) = base == 0 ? ("rows", "columns") : ("columns", "rows")
                    hit = Step(technique: n == 2 ? .xWing : .swordfish, eliminations: out, pattern: cells,
                               units: combo.map { Unit(index: base + $0) }, digits: [d],
                               nudge: "Follow the \(d)s across \(b) \(bases).",
                               explanation: "In \(b) \(bases), \(d) only fits in \(c) \(covers). Those \(b) will supply the \(d) for \(n == 2 ? "both" : "all three") \(c), so \(d) can't be anywhere else in them.")
                    return true
                }
                if let hit { return hit }
            }
        }
        return nil
    }

    // MARK: Wings

    private func xyWing() -> Step? {
        for p in 0..<81 where cands[p].count == 2 {
            let wings = Board.peers[p].filter { cands[$0].count == 2 && cands[$0].intersection(cands[p]).count == 1 }
            for (i, a) in wings.enumerated() {
                for b in wings[(i + 1)...] {
                    let z = cands[a].intersection(cands[b]).subtracting(cands[p])
                    // The pincers must take different pivot digits, or the pivot proves nothing.
                    guard z.count == 1, cands[a] != cands[b] else { continue }
                    let d = z.first
                    let out = commonPeers([a, b]).filter { cands[$0].has(d) && $0 != p }.map { Mark($0, d) }
                    guard !out.isEmpty else { continue }
                    let xy = cands[p].digits
                    return Step(technique: .xyWing, eliminations: out, pattern: [p], secondary: [a, b], units: [],
                                digits: xy + [d],
                                nudge: "Find a cell with only \(xy.list), then the two-digit cells it can see.",
                                explanation: "The pivot in \(Board.name(p)) is \(xy[0]) or \(xy[1]). Either way, one of the two pincers becomes \(d). Any cell that sees both pincers can't be \(d).")
                }
            }
        }
        return nil
    }

    private func xyzWing() -> Step? {
        for p in 0..<81 where cands[p].count == 3 {
            let wings = Board.peers[p].filter { cands[$0].count == 2 && cands[$0].isSubset(of: cands[p]) }
            for (i, a) in wings.enumerated() {
                for b in wings[(i + 1)...] where cands[a] != cands[b] {
                    let d = cands[a].intersection(cands[b]).first
                    let out = commonPeers([a, b, p]).filter { cands[$0].has(d) }.map { Mark($0, d) }
                    guard !out.isEmpty else { continue }
                    return Step(technique: .xyzWing, eliminations: out, pattern: [p], secondary: [a, b],
                                digits: cands[p].digits,
                                nudge: "Find a cell with only \(cands[p].digits.list), then the two-digit cells it can see.",
                                explanation: "However the pivot in \(Board.name(p)) turns out, either it or one of the two pincers is \(d). A cell that sees all three can't be \(d).")
                }
            }
        }
        return nil
    }

    // MARK: Chains

    private func coloring() -> Step? {
        for d in 1...9 {
            var links = [[Int]](repeating: [], count: 81)
            for unit in Board.units {
                let s = unit.filter { cands[$0].has(d) }
                if s.count == 2 { links[s[0]].append(s[1]); links[s[1]].append(s[0]) }
            }
            var color = [Int](repeating: -1, count: 81)
            for start in 0..<81 where color[start] < 0 && !links[start].isEmpty {
                var groups: [[Int]] = [[start], []]
                var queue = [start]
                color[start] = 0
                while let c = queue.popLast() {
                    for n in links[c] where color[n] < 0 {
                        color[n] = 1 - color[c]
                        groups[color[n]].append(n)
                        queue.append(n)
                    }
                }
                guard groups[0].count + groups[1].count >= 4 else { continue }
                // One color twice in a unit: that color is false everywhere.
                for k in 0...1 {
                    let g = groups[k]
                    if g.indices.contains(where: { i in g[(i + 1)...].contains { Board.sees(g[i], $0) } }) {
                        return Step(technique: .coloring, eliminations: g.sorted().map { Mark($0, d) },
                                    pattern: groups[1 - k].sorted(), secondary: g.sorted(), digits: [d],
                                    nudge: "Trace the \(d)s through units where it has exactly two places.",
                                    explanation: "Exactly one color holds the \(d)s. The second color would put two \(d)s in the same unit, so that whole color is ruled out.")
                    }
                }
                let out = (0..<81).filter { c in
                    cands[c].has(d) && !groups[0].contains(c) && !groups[1].contains(c)
                        && groups[0].contains { Board.sees($0, c) } && groups[1].contains { Board.sees($0, c) }
                }.map { Mark($0, d) }
                guard !out.isEmpty else { continue }
                return Step(technique: .coloring, eliminations: out, pattern: groups[0].sorted(), secondary: groups[1].sorted(), digits: [d],
                            nudge: "Trace the \(d)s through units where it has exactly two places.",
                            explanation: "Exactly one color holds the \(d)s. A cell that sees both colors will always see a \(d), so it can't be one.")
            }
        }
        return nil
    }

    private func xyChain() -> Step? {
        let pairs = (0..<81).filter { cands[$0].count == 2 }
        // Breadth-first from each end, so the shortest and most readable chain wins.
        var best: (path: [Int], digit: Int, out: [Mark])?
        for start in pairs {
            for z in cands[start].digits {
                var carry = cands[start]
                carry.remove(z)
                var seen = Set([start * 10 + carry.first])
                var queue: [(path: [Int], carry: Int)] = [([start], carry.first)]
                var head = 0
                while head < queue.count {
                    let (path, x) = queue[head]
                    head += 1
                    if path.count >= min(best?.path.count ?? 13, 12) { break }
                    for n in pairs where Board.sees(path.last!, n) && cands[n].has(x) && !path.contains(n) {
                        var rest = cands[n]
                        rest.remove(x)
                        let y = rest.first
                        guard seen.insert(n * 10 + y).inserted else { continue }
                        let next = path + [n]
                        if y == z, next.count >= 4 {
                            let out = commonPeers([start, n]).filter { cands[$0].has(z) && !next.contains($0) }.map { Mark($0, z) }
                            if !out.isEmpty { best = (next, z, out); break }
                        }
                        queue.append((next, y))
                    }
                }
            }
        }
        guard let best else { return nil }
        let ends = [best.path.first!, best.path.last!]
        return Step(technique: .xyChain, eliminations: best.out, pattern: best.path, secondary: ends, digits: [best.digit],
                    nudge: "Look for a chain of two-digit cells that starts and ends with \(best.digit).",
                    explanation: "Follow the chain of two-digit cells. If one end isn't \(best.digit), the other end must be. Any cell that sees both ends can't be \(best.digit).")
    }

    private func commonPeers(_ cells: [Int]) -> [Int] {
        Board.peers[cells[0]].filter { p in cells.dropFirst().allSatisfy { Board.sees($0, p) } }
    }
}

/// Calls `body` with each n-sized combination until it returns true.
private func forEachCombination(_ items: [Int], _ n: Int, _ body: ([Int]) -> Bool) {
    var pick: [Int] = []
    func go(_ from: Int) -> Bool {
        if pick.count == n { return body(pick) }
        var i = from
        while i <= items.count - (n - pick.count) {
            pick.append(items[i])
            if go(i + 1) { return true }
            pick.removeLast()
            i += 1
        }
        return false
    }
    _ = go(0)
}

private extension String {
    var sentence: String { prefix(1).uppercased() + dropFirst() }
}
private extension Int {
    var word: String { ["zero", "one", "two", "three", "four"][self] }
}
private extension [Int] {
    var list: String { map(String.init).list }
}
private extension [String] {
    var list: String { count < 2 ? joined() : dropLast().joined(separator: ", ") + " and " + last! }
}
