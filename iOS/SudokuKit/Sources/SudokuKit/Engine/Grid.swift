/// A 9×9 grid of digits. 0 means empty. Cells are numbered 0...80, left to right, top to bottom.
public struct Grid: Hashable, Sendable {
    public var cells: [UInt8]

    public init() { cells = Array(repeating: 0, count: 81) }

    public init?(cells: [UInt8]) {
        guard cells.count == 81, cells.allSatisfy({ $0 <= 9 }) else { return nil }
        self.cells = cells
    }

    /// Reads a puzzle from text. Digits 1–9 are clues; `0`, `.`, `_`, `*` are blanks.
    /// Whitespace and the usual ASCII-art separators are ignored.
    public init?(_ text: String) {
        var out: [UInt8] = []
        for ch in text.unicodeScalars {
            switch ch {
            case "0"..."9": out.append(UInt8(ch.value - 48))
            case ".", "_", "*": out.append(0)
            case " ", "\n", "\r", "\t", "|", "-", "+", ",": continue
            default: return nil
            }
            if out.count > 81 { return nil }
        }
        self.init(cells: out)
    }

    public subscript(_ cell: Int) -> Int {
        get { Int(cells[cell]) }
        set { cells[cell] = UInt8(newValue) }
    }

    /// 81 characters, blanks as `0`. This is the interchange format shared with other platforms.
    public var string: String { cells.map(String.init).joined() }
    public var clueCount: Int { cells.reduce(0) { $0 + ($1 == 0 ? 0 : 1) } }
    public var isFull: Bool { !cells.contains(0) }

    /// Cells whose digit repeats in a row, column or box.
    public var conflicts: Set<Int> {
        var bad = Set<Int>()
        for unit in Board.units {
            var seen = [Int](repeating: -1, count: 10)
            for cell in unit where self[cell] != 0 {
                let d = self[cell]
                if seen[d] >= 0 { bad.insert(seen[d]); bad.insert(cell) } else { seen[d] = cell }
            }
        }
        return bad
    }

    public var isSolved: Bool { isFull && conflicts.isEmpty }

    /// Digits that may legally go in an empty cell, as a bit set.
    public func candidates(at cell: Int) -> DigitSet {
        guard self[cell] == 0 else { return [] }
        var used = DigitSet()
        for p in Board.peers[cell] where self[p] != 0 { used.insert(self[p]) }
        return DigitSet.all.subtracting(used)
    }
}

extension Grid: Codable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        guard let g = Grid(try c.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Not an 81-cell grid")
        }
        self = g
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(string)
    }
}

/// A set of digits 1...9 packed into bits 1...9.
public struct DigitSet: OptionSet, Hashable, Sendable, Codable {
    public var rawValue: UInt16
    @inlinable public init(rawValue: UInt16) { self.rawValue = rawValue }
    @inlinable public init(_ digit: Int) { rawValue = 1 << UInt16(digit) }
    public init(digits: [Int]) { self.init(); digits.forEach { insert($0) } }

    public static let all = DigitSet(rawValue: 0b11_1111_1110)

    @inlinable public var count: Int { rawValue.nonzeroBitCount }
    @inlinable public var first: Int { rawValue.trailingZeroBitCount }
    @inlinable public func has(_ digit: Int) -> Bool { rawValue & (1 << UInt16(digit)) != 0 }
    @inlinable public mutating func insert(_ digit: Int) { rawValue |= 1 << UInt16(digit) }
    @inlinable public mutating func remove(_ digit: Int) { rawValue &= ~(1 << UInt16(digit)) }
    public mutating func toggle(_ digit: Int) { rawValue ^= 1 << UInt16(digit) }
    public var digits: [Int] { (1...9).filter(has) }

    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(UInt16.self) & DigitSet.all.rawValue
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}

/// A row, column or box.
public enum Unit: Hashable, Sendable, Codable {
    case row(Int), column(Int), box(Int)

    /// Index into `Board.units`.
    public var index: Int {
        switch self {
        case .row(let i): i
        case .column(let i): 9 + i
        case .box(let i): 18 + i
        }
    }
    public init(index: Int) {
        self = index < 9 ? .row(index) : index < 18 ? .column(index - 9) : .box(index - 18)
    }
    public var cells: [Int] { Board.units[index] }
    public var name: String {
        switch self {
        case .row(let i): "row \(i + 1)"
        case .column(let i): "column \(i + 1)"
        case .box(let i): "the \(Board.boxNames[i]) box"
        }
    }
}

/// Fixed geometry of the board.
public enum Board {
    public static func row(_ c: Int) -> Int { c / 9 }
    public static func column(_ c: Int) -> Int { c % 9 }
    public static func box(_ c: Int) -> Int { c / 27 * 3 + c % 9 / 3 }

    static let boxNames = ["top-left", "top-middle", "top-right", "middle-left", "center",
                           "middle-right", "bottom-left", "bottom-middle", "bottom-right"]

    /// Rows 0–8, columns 9–17, boxes 18–26.
    public static let units: [[Int]] = {
        let rows = (0..<9).map { r in (0..<9).map { r * 9 + $0 } }
        let cols = (0..<9).map { c in (0..<9).map { $0 * 9 + c } }
        let boxes = (0..<9).map { b in (0..<9).map { (b / 3 * 3 + $0 / 3) * 9 + b % 3 * 3 + $0 % 3 } }
        return rows + cols + boxes
    }()
    public static let peers: [[Int]] = (0..<81).map { c in
        (0..<81).filter { $0 != c && (row($0) == row(c) || column($0) == column(c) || box($0) == box(c)) }
    }
    static let isPeer: [Bool] = (0..<81 * 81).map { i in
        let a = i / 81, b = i % 81
        return a != b && (row(a) == row(b) || column(a) == column(b) || box(a) == box(b))
    }
    @inline(__always) public static func sees(_ a: Int, _ b: Int) -> Bool { isPeer[a * 81 + b] }
    public static func units(of c: Int) -> [Unit] { [.row(row(c)), .column(column(c)), .box(box(c))] }
    public static func name(_ c: Int) -> String { "row \(row(c) + 1), column \(column(c) + 1)" }
}
