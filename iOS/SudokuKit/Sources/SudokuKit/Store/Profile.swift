import Foundation

public enum Appearance: String, CaseIterable, Codable, Sendable { case system, light, dark }
public enum MistakeCheck: String, CaseIterable, Codable, Sendable { case instant, conflicts, off }
public enum InputMode: String, CaseIterable, Codable, Sendable { case cellFirst, digitFirst }

public struct Settings: Hashable, Sendable, Codable {
    public var theme = ThemeID.ink
    public var appearance = Appearance.system
    public var check = MistakeCheck.instant
    public var input = InputMode.cellFirst
    public var highlightPeers = true
    public var highlightSame = true
    public var cleanNotes = true
    public var showTimer = true
    public var showRemaining = true
    public var sound = true
    public var haptics = true
    public var keepAwake = true

    public init() {}

    /// Reads whatever is present and falls back to defaults, so old and new files both load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ fallback: T) -> T { (try? c.decode(T.self, forKey: k)) ?? fallback }
        theme = get(.theme, .ink)
        appearance = get(.appearance, .system)
        check = get(.check, .instant)
        input = get(.input, .cellFirst)
        highlightPeers = get(.highlightPeers, true)
        highlightSame = get(.highlightSame, true)
        cleanNotes = get(.cleanNotes, true)
        showTimer = get(.showTimer, true)
        showRemaining = get(.showRemaining, true)
        sound = get(.sound, true)
        haptics = get(.haptics, true)
        keepAwake = get(.keepAwake, true)
    }
}

public struct Avatar: Hashable, Sendable, Codable {
    public var symbol: String
    public var color: Int
    public init(symbol: String = "hare.fill", color: Int = 0) { self.symbol = symbol; self.color = color }

    public static let symbols = ["hare.fill", "tortoise.fill", "bird.fill", "fish.fill", "cat.fill", "dog.fill",
                                 "leaf.fill", "moon.stars.fill", "bolt.fill", "crown.fill", "star.fill", "heart.fill"]
    /// White symbols stay readable on all of these.
    public static let colors = [0x3B5BDB, 0x0B7285, 0x2B7A3E, 0xB3470E, 0xB02A5B, 0x7038B8, 0x495057, 0x8A5A00]
}

public struct Profile: Sendable, Codable, Identifiable {
    public var id: UUID
    public var name: String
    public var avatar: Avatar
    public var createdAt: Date
    public var settings: Settings
    public private(set) var records: [GameRecord]
    /// Badge id to the date it was earned. Badges are never taken away.
    public private(set) var badges: [String: Date]
    public private(set) var lessonsRead: Set<Technique>
    public private(set) var tutorialDone: Bool

    public init(name: String, avatar: Avatar = Avatar(), now: Date = .now) {
        id = UUID()
        self.name = name
        self.avatar = avatar
        createdAt = now
        settings = Settings()
        records = []
        badges = [:]
        lessonsRead = []
        tutorialDone = false
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        avatar = (try? c.decode(Avatar.self, forKey: .avatar)) ?? Avatar()
        createdAt = (try? c.decode(Date.self, forKey: .createdAt)) ?? .now
        settings = (try? c.decode(Settings.self, forKey: .settings)) ?? Settings()
        records = try c.decodeIfPresent([GameRecord].self, forKey: .records) ?? []
        badges = try c.decodeIfPresent([String: Date].self, forKey: .badges) ?? [:]
        lessonsRead = Set((try c.decodeIfPresent([String].self, forKey: .lessonsRead) ?? []).compactMap(Technique.init))
        tutorialDone = try c.decodeIfPresent(Bool.self, forKey: .tutorialDone) ?? false
    }

    public var stats: Stats { Stats(records) }

    /// Files a finished game. Safe to call twice for the same game.
    /// Returns the badges it earned.
    @discardableResult
    public mutating func finish(_ game: Game, at date: Date = .now, timeZone: TimeZone = .current) -> [Badge] {
        guard game.isSolved, !records.contains(where: { $0.id == game.id }) else { return [] }
        records.append(GameRecord(game, at: date, timeZone: timeZone))
        return awardBadges(at: date)
    }

    @discardableResult
    public mutating func finishTutorial(at date: Date = .now) -> [Badge] {
        tutorialDone = true
        return awardBadges(at: date)
    }

    @discardableResult
    public mutating func read(_ lesson: Technique, at date: Date = .now) -> [Badge] {
        lessonsRead.insert(lesson)
        return awardBadges(at: date)
    }

    public func progress(_ badge: Badge, stats: Stats) -> Int {
        BadgeBoard.progress(badge, stats: stats, tutorialDone: tutorialDone, lessonsRead: lessonsRead.count)
    }

    private mutating func awardBadges(at date: Date) -> [Badge] {
        let s = stats
        let new = BadgeBoard.all.filter { badges[$0.id] == nil && progress($0, stats: s) >= $0.target }
        for b in new { badges[b.id] = date }
        return new
    }

    public mutating func resetProgress() {
        records = []; badges = [:]; lessonsRead = []; tutorialDone = false
    }

    mutating func assignNewID() { id = UUID() }
}
