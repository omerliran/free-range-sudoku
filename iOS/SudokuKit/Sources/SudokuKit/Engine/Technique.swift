/// The human solving techniques the game knows, easiest first.
public enum Technique: String, CaseIterable, Codable, Sendable, Identifiable {
    case lastCell, hiddenSingle, nakedSingle
    case pointing, claiming, nakedPair
    case hiddenPair, nakedTriple, hiddenTriple, nakedQuad
    case xWing, xyWing, swordfish
    case xyzWing, coloring, xyChain

    public var id: String { rawValue }
    public var rank: Int { Self.allCases.firstIndex(of: self)! }

    /// The easiest level whose puzzles may need this technique.
    public var difficulty: Difficulty {
        switch self {
        case .lastCell: .starter
        case .hiddenSingle: .beginner
        case .nakedSingle: .easy
        case .pointing, .claiming, .nakedPair: .medium
        case .hiddenPair, .nakedTriple, .hiddenTriple, .nakedQuad: .hard
        case .xWing, .xyWing, .swordfish: .expert
        case .xyzWing, .coloring, .xyChain: .master
        }
    }

    public var name: String {
        switch self {
        case .lastCell: "Last Free Cell"
        case .hiddenSingle: "Hidden Single"
        case .nakedSingle: "Naked Single"
        case .pointing: "Pointing Cells"
        case .claiming: "Claiming Cells"
        case .nakedPair: "Naked Pair"
        case .hiddenPair: "Hidden Pair"
        case .nakedTriple: "Naked Triple"
        case .hiddenTriple: "Hidden Triple"
        case .nakedQuad: "Naked Quad"
        case .xWing: "X-Wing"
        case .xyWing: "XY-Wing"
        case .swordfish: "Swordfish"
        case .xyzWing: "XYZ-Wing"
        case .coloring: "Simple Coloring"
        case .xyChain: "XY-Chain"
        }
    }

    public var summary: String {
        switch self {
        case .lastCell: "Eight are filled, so the ninth is known."
        case .hiddenSingle: "A digit with only one possible home."
        case .nakedSingle: "A cell with only one possible digit."
        case .pointing: "A box aims a digit down a line."
        case .claiming: "A line locks a digit inside a box."
        case .nakedPair: "Two cells that share the same two digits."
        case .hiddenPair: "Two digits that share the same two cells."
        case .nakedTriple: "Three cells that share three digits."
        case .hiddenTriple: "Three digits that share three cells."
        case .nakedQuad: "Four cells that share four digits."
        case .xWing: "A rectangle that pins down one digit."
        case .xyWing: "A pivot with two pincers."
        case .swordfish: "An X-Wing stretched over three lines."
        case .xyzWing: "A three-digit pivot with two pincers."
        case .coloring: "Follow one digit through either-or links."
        case .xyChain: "A chain of two-digit cells."
        }
    }

    public var lesson: String {
        switch self {
        case .lastCell:
            "When a row, column or box has a single empty cell, that cell takes the one digit still missing. Scan for nearly full rows, columns and boxes first. They are free moves."
        case .hiddenSingle:
            "Pick a digit and look at one box. Every matching digit nearby rules out a whole row or column. If only one empty cell in the box survives, the digit goes there, even if the cell could take other digits too. The same idea works in rows and columns."
        case .nakedSingle:
            "Look at one empty cell and cross off every digit already in its row, column and box. If eight digits are gone, the ninth is the answer."
        case .pointing:
            "Sometimes every place for a digit inside a box lies on the same row or column. You don't know which cell it is yet, but the digit must be on that line inside the box. So it can't be anywhere else on the line."
        case .claiming:
            "This is Pointing Cells in reverse. When every place for a digit in a row or column falls inside one box, the line claims the digit for that box. Remove it from the rest of the box."
        case .nakedPair:
            "Two cells in the same unit that can only hold the same two digits will use both of them up. You don't know the order, but no other cell in the unit can have either digit."
        case .hiddenPair:
            "When two digits can only go in the same two cells of a unit, those cells are taken. Any other notes in the two cells can go."
        case .nakedTriple:
            "Three cells in a unit that hold only three digits between them will use up all three. Each cell doesn't need all three notes. The digits come off every other cell in the unit."
        case .hiddenTriple:
            "When three digits only fit in the same three cells of a unit, those cells are reserved for them. Clear every other note from the three cells."
        case .nakedQuad:
            "Four cells in a unit that hold only four digits between them will use up all four. Remove those digits from the rest of the unit."
        case .xWing:
            "Find a digit with exactly two places in one row, and exactly two places in another row, in the same two columns. The digit must sit at opposite corners of that rectangle, so each column gets it once. It can leave every other cell in both columns. It also works with rows and columns swapped."
        case .xyWing:
            "Start with a pivot cell holding two digits, X and Y. Find two pincers it can see, one holding X and Z and the other Y and Z. Whichever way the pivot goes, one pincer becomes Z. Any cell that sees both pincers can't be Z."
        case .swordfish:
            "An X-Wing with three lines. If a digit appears in at most three places in each of three rows, all within the same three columns, those columns get the digit from those rows. Remove it from the rest of the three columns."
        case .xyzWing:
            "Like an XY-Wing, but the pivot also holds Z. One of the three cells must be Z, so any cell that sees all three can't be Z."
        case .coloring:
            "Choose a digit and link units where it has exactly two places. Color the two ends of each link with alternating colors. Exactly one color is true. A cell that sees both colors can't hold the digit, and if one color appears twice in a unit, that color is false."
        case .xyChain:
            "Link cells that hold two digits so each neighbor shares one digit with the next. If the chain starts and ends on the same digit, one of its two ends must be that digit. Any cell that sees both ends can't hold it."
        }
    }
}

public enum Difficulty: String, CaseIterable, Codable, Sendable, Identifiable, Comparable {
    case starter, beginner, easy, medium, hard, expert, master

    public var id: String { rawValue }
    public var level: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (a: Self, b: Self) -> Bool { a.level < b.level }

    public var name: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    public var summary: String {
        switch self {
        case .starter: "One number missing at a time"
        case .beginner: "Plenty of clues, simple scanning"
        case .easy: "A relaxed solve"
        case .medium: "Notes start to help"
        case .hard: "Pairs and triples"
        case .expert: "Wings and fish"
        case .master: "Coloring and long chains"
        }
    }
    public var basePoints: Int { [25, 100, 200, 350, 600, 1000, 1500][level] }
    /// Finishing within this many seconds earns a speed bonus.
    public var parSeconds: Int { [120, 300, 420, 720, 1200, 1800, 2700][level] }
}
