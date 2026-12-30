import Foundation

/// A calendar day with no time zone attached, always Gregorian. Sorts and hashes by day.
public struct DayKey: Hashable, Sendable, Comparable, Codable, CustomStringConvertible {
    /// Days since 1970-01-01.
    public let ordinal: Int

    public init(ordinal: Int) { self.ordinal = ordinal }

    public init(year: Int, month: Int, day: Int) {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        ordinal = era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468
    }

    /// The local day containing `date`.
    public init(_ date: Date, timeZone: TimeZone = .current) {
        let seconds = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
        ordinal = Int((seconds / 86_400).rounded(.down))
    }

    public init?(_ text: String) {
        let p = text.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]), (1...31).contains(p[2]) else { return nil }
        self.init(year: p[0], month: p[1], day: p[2])
        guard description == text else { return nil }
    }

    public var ymd: (year: Int, month: Int, day: Int) {
        let z = ordinal + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, doy - (153 * mp + 2) / 5 + 1)
    }

    /// 0 = Monday ... 6 = Sunday.
    public var weekday: Int { ((ordinal + 3) % 7 + 7) % 7 }
    public func adding(_ days: Int) -> DayKey { DayKey(ordinal: ordinal + days) }
    public static func < (a: DayKey, b: DayKey) -> Bool { a.ordinal < b.ordinal }

    public var description: String {
        let (y, m, d) = ymd
        func pad(_ n: Int, _ w: Int) -> String { String(repeating: "0", count: max(0, w - String(n).count)) + String(n) }
        return "\(pad(y, 4))-\(pad(m, 2))-\(pad(d, 2))"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        guard let k = DayKey(try c.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Bad day")
        }
        self = k
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}

/// The daily puzzle comes from the date alone, so everyone gets the same one with no server.
public enum Daily {
    public static let firstDay = DayKey(year: 2026, month: 1, day: 1)

    /// The week starts gently and peaks on Saturday.
    public static func difficulty(on day: DayKey) -> Difficulty {
        [.easy, .easy, .medium, .medium, .hard, .expert, .medium][day.weekday]
    }
    public static func puzzle(on day: DayKey) -> Puzzle {
        Generator.puzzle(difficulty(on: day), seed: stableHash("daily-\(day)"))
    }
}
