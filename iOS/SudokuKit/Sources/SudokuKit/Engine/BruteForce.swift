/// Fast backtracking search. Used to prove a puzzle has exactly one answer, never to give hints.
public struct BruteForce {
    private var cells: [UInt8]
    private var rows = [UInt16](repeating: 0, count: 9)
    private var cols = [UInt16](repeating: 0, count: 9)
    private var boxes = [UInt16](repeating: 0, count: 9)
    private var empties: [Int] = []
    private var found = 0
    private var limit = 0
    private var first: [UInt8]?
    private var valid = true

    private init(_ grid: Grid) {
        cells = grid.cells
        for c in 0..<81 {
            if cells[c] == 0 { empties.append(c); continue }
            let bit = UInt16(1) << UInt16(cells[c])
            let r = c / 9, k = c % 9, b = Board.box(c)
            if (rows[r] | cols[k] | boxes[b]) & bit != 0 { valid = false }
            rows[r] |= bit; cols[k] |= bit; boxes[b] |= bit
        }
    }

    /// Counts solutions, stopping at `limit`.
    public static func countSolutions(_ grid: Grid, limit: Int = 2) -> Int {
        var s = BruteForce(grid)
        guard s.valid else { return 0 }
        s.limit = limit
        s.search(from: 0)
        return s.found
    }

    public static func hasUniqueSolution(_ grid: Grid) -> Bool { countSolutions(grid) == 1 }

    /// The answer, if there is exactly one.
    public static func solve(_ grid: Grid) -> Grid? {
        var s = BruteForce(grid)
        guard s.valid else { return nil }
        s.limit = 2
        s.search(from: 0)
        return s.found == 1 ? s.first.flatMap(Grid.init(cells:)) : nil
    }

    private mutating func search(from depth: Int) {
        if depth == empties.count {
            found += 1
            if first == nil { first = cells }
            return
        }
        // Branch on the cell with the fewest options.
        var best = depth, bestCount = 10
        var bestMask: UInt16 = 0
        for i in depth..<empties.count {
            let c = empties[i]
            let mask = ~(rows[c / 9] | cols[c % 9] | boxes[c / 27 * 3 + c % 9 / 3]) & 0b11_1111_1110
            let n = mask.nonzeroBitCount
            if n < bestCount { best = i; bestCount = n; bestMask = mask; if n <= 1 { break } }
        }
        if bestCount == 0 { return }
        empties.swapAt(depth, best)
        let c = empties[depth], r = c / 9, k = c % 9, b = c / 27 * 3 + c % 9 / 3
        var mask = bestMask
        while mask != 0 {
            let bit = mask & (~mask &+ 1)
            mask ^= bit
            rows[r] |= bit; cols[k] |= bit; boxes[b] |= bit
            cells[c] = UInt8(bit.trailingZeroBitCount)
            search(from: depth + 1)
            rows[r] ^= bit; cols[k] ^= bit; boxes[b] ^= bit
            if found >= limit { break }
        }
        cells[c] = 0
        empties.swapAt(depth, best)
    }
}
