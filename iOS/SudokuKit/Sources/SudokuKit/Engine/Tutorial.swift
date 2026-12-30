/// The beginner lesson. It lives here, not in the UI, so tests can prove every step is solvable.
public enum Tutorial {
    public enum Task: Hashable, Sendable {
        /// Read and continue.
        case read
        /// Enter the missing digit in the one blank cell.
        case enter(cell: Int)
        /// Tap the one cell in the box where this digit can go.
        case find(digit: Int, cell: Int)
        /// Write exactly these notes in a cell.
        case note(cell: Int, digits: DigitSet)
    }
    public struct Step: Hashable, Sendable {
        public var title: String, text: String, task: Task
        public var units: [Unit] = []
        public var praise = ""
    }

    public static let clues = Grid("530070000600195000098000060800060003400803001700020006060000280000419005000080079")!
    public static let answer = Grid("534678912672195348198342567859761423426853791713924856961537284287419635345286179")!

    public static let steps = [
        Step(title: "Fill the board", text: "A sudoku has 9 rows, 9 columns and 9 boxes. When it's finished, each of them holds every number from 1 to 9 exactly once.", task: .read),
        Step(title: "Rows", text: "This row is missing one number. Every other number from 1 to 9 is already there. Which one is it?",
             task: .enter(cell: 31), units: [.row(3)], praise: "That's it. The row now has 1 to 9."),
        Step(title: "Columns", text: "Columns work the same way. Which number is missing here?",
             task: .enter(cell: 65), units: [.column(2)], praise: "Right. No repeats, nothing missing."),
        Step(title: "Boxes", text: "And so do the 3 by 3 boxes. What's missing from this one?",
             task: .enter(cell: 50), units: [.box(4)], praise: "Good. Those are all the rules."),
        Step(title: "Scanning", text: "Where does 1 go in the shaded box? A row or column that already has a 1 can't take another. Tap the only cell left.",
             task: .find(digit: 1, cell: 78), units: [.box(8)], praise: "Exactly. This is how most numbers are found."),
        Step(title: "Notes", text: "Not sure yet? Write small notes. This cell can only be 1 or 2, so note both.",
             task: .note(cell: 18, digits: DigitSet(digits: [1, 2])), praise: "As the board fills up, one of them will drop out."),
        Step(title: "You're ready", text: "Stuck? Tap Hint. It explains the next step before it gives anything away. There's no limit, and mistakes never end your game.", task: .read),
    ]
}
