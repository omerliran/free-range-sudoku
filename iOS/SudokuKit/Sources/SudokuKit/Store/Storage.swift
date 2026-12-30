import Foundation

/// Plain JSON files on disk, one folder per profile. Nothing leaves the device.
public final class Storage {
    struct Index: Codable { var active: UUID?; var order: [UUID] = [] }
    public struct Backup: Codable { public var version = 1; public var profile: Profile; public var games: [Game] }
    public enum BackupError: Error { case unreadable, newerVersion }

    private let root: URL
    private let fm = FileManager.default
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        e.outputFormatting = [.sortedKeys]
        return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }()

    public init(root: URL) throws {
        self.root = root
        try fm.createDirectory(at: root.appending(path: "profiles"), withIntermediateDirectories: true)
    }

    private var indexURL: URL { root.appending(path: "index.json") }
    private func folder(_ id: UUID) -> URL { root.appending(path: "profiles/\(id.uuidString)") }
    private func gameURL(_ id: UUID, _ slot: String) -> URL { folder(id).appending(path: "games/\(slot).json") }

    // MARK: Profiles

    /// Every readable profile, in the order they were made. A damaged file is set aside, not deleted.
    public func loadProfiles() -> (profiles: [Profile], active: UUID?) {
        let index = read(Index.self, indexURL) ?? Index()
        let folders = (try? fm.contentsOfDirectory(at: root.appending(path: "profiles"), includingPropertiesForKeys: nil)) ?? []
        let found = folders.compactMap { read(Profile.self, $0.appending(path: "profile.json")) }
        let rank = Dictionary(uniqueKeysWithValues: Set(index.order).map { ($0, index.order.firstIndex(of: $0)!) })
        let sorted = found.sorted { (rank[$0.id] ?? .max, $0.createdAt) < (rank[$1.id] ?? .max, $1.createdAt) }
        let active = sorted.contains { $0.id == index.active } ? index.active : sorted.first?.id
        return (sorted, active)
    }

    public func saveIndex(order: [UUID], active: UUID?) throws {
        try write(Index(active: active, order: order), indexURL)
    }

    public func save(_ profile: Profile) throws {
        try fm.createDirectory(at: folder(profile.id).appending(path: "games"), withIntermediateDirectories: true)
        try write(profile, folder(profile.id).appending(path: "profile.json"))
    }

    public func deleteProfile(_ id: UUID) throws { try fm.removeItem(at: folder(id)) }

    // MARK: Unfinished games

    public func loadGames(_ profile: UUID) -> [String: Game] {
        let files = (try? fm.contentsOfDirectory(at: folder(profile).appending(path: "games"), includingPropertiesForKeys: nil)) ?? []
        let games = files.filter { $0.pathExtension == "json" }.compactMap { read(Game.self, $0) }.filter(\.isIntact)
        return Dictionary(games.map { ($0.slot, $0) }, uniquingKeysWith: { a, _ in a })
    }

    public func save(_ game: Game, for profile: UUID) throws {
        try fm.createDirectory(at: folder(profile).appending(path: "games"), withIntermediateDirectories: true)
        try write(game, gameURL(profile, game.slot))
    }

    public func deleteGame(_ slot: String, for profile: UUID) {
        try? fm.removeItem(at: gameURL(profile, slot))
    }

    // MARK: Backup

    public func backup(_ profile: Profile) throws -> Data {
        try encoder.encode(Backup(profile: profile, games: Array(loadGames(profile.id).values)))
    }

    /// Restores a backup as a new profile, so it can never overwrite an existing one.
    public func restore(_ data: Data) throws -> Profile {
        guard var b = try? decoder.decode(Backup.self, from: data) else { throw BackupError.unreadable }
        guard b.version <= 1 else { throw BackupError.newerVersion }
        b.profile.assignNewID()
        try save(b.profile)
        for g in b.games where g.isIntact { try save(g, for: b.profile.id) }
        return b.profile
    }

    // MARK: Files

    private func write<T: Encodable>(_ value: T, _ url: URL) throws {
        try encoder.encode(value).write(to: url, options: .atomic)
    }

    private func read<T: Decodable>(_ type: T.Type, _ url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let value = try? decoder.decode(type, from: data) { return value }
        let aside = url.appendingPathExtension("damaged")
        try? fm.removeItem(at: aside)
        try? fm.moveItem(at: url, to: aside)
        return nil
    }
}

extension Game {
    /// Guards against hand-edited or truncated files that would crash the board.
    var isIntact: Bool {
        cells.count == 81 && puzzle.solution.isSolved
            && cells.allSatisfy { (0...9).contains($0.digit) }
            && (0..<81).allSatisfy { puzzle.clues[$0] == 0 || (puzzle.clues[$0] == puzzle.solution[$0] && cells[$0].digit == puzzle.clues[$0]) }
            && hasValidHistory
    }
}
