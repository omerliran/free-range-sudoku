/// A real position where a technique is the next move, for the Learn tab.
public struct LessonExample: Sendable {
    public let grid: Grid
    public let notes: [DigitSet]
    public let step: Step

    public init?(_ technique: Technique) {
        guard let data = LessonData.positions[technique], let grid = Grid(data.grid) else { return nil }
        let notes = data.notes.split(separator: " ").compactMap { UInt16($0, radix: 36).map { DigitSet(rawValue: $0 << 1) } }
        guard notes.count == 81,
              let step = LogicSolver(grid, excluded: notes.map { DigitSet.all.subtracting($0) }).find(technique) else { return nil }
        self.grid = grid; self.notes = notes; self.step = step
    }
}
