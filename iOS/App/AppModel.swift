import SudokuKit
import SwiftUI

/// Everything the app remembers, for the profile that's playing now.
@Observable
final class AppModel {
    private(set) var profiles: [Profile] = []
    private(set) var active: UUID?
    /// Unfinished games by save slot.
    private(set) var games: [String: Game] = [:]
    private(set) var stats = Stats([])
    var playing: GameSession?
    var showTutorial = false
    var saveFailed = false
    private(set) var preparing: Difficulty?

    private let storage: Storage

    init() {
        var root = URL.applicationSupportDirectory.appending(path: "Sudoku")
        #if DEBUG
        // UI tests pass a folder so they never touch real progress.
        if let path = ProcessInfo.processInfo.environment["TEST_DATA"] {
            root = path.hasPrefix("/") ? URL(filePath: path) : .temporaryDirectory.appending(path: path)
        }
        #endif
        do { storage = try Storage(root: root) } catch {
            // Still playable if the disk is full; `saveFailed` tells the player.
            storage = try! Storage(root: .temporaryDirectory.appending(path: "Sudoku"))
        }
        let loaded = storage.loadProfiles()
        profiles = loaded.profiles
        activate(loaded.active)
    }

    // MARK: Profiles

    var profile: Profile {
        get { profiles.first { $0.id == active } ?? Profile(name: "") }
        set {
            guard let i = profiles.firstIndex(where: { $0.id == newValue.id }) else { return }
            profiles[i] = newValue
            attempt { try storage.save(newValue) }
        }
    }
    var settings: Settings {
        get { profile.settings }
        set { profile.settings = newValue }
    }

    private func activate(_ id: UUID?) {
        active = id
        games = id.map(storage.loadGames) ?? [:]
        stats = profile.stats
    }

    private func attempt(_ work: () throws -> Void) {
        do { try work() } catch { saveFailed = true }
    }

    private func saveIndex() { attempt { try storage.saveIndex(order: profiles.map(\.id), active: active) } }

    func switchTo(_ id: UUID) {
        activate(id)
        saveIndex()
    }

    func addProfile(name: String, avatar: Avatar) {
        var p = Profile(name: name, avatar: avatar)
        if active != nil { p.settings.theme = settings.theme }
        profiles.append(p)
        attempt { try storage.save(p) }
        switchTo(p.id)
    }

    func update(_ id: UUID, name: String, avatar: Avatar) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[i].name = name
        profiles[i].avatar = avatar
        attempt { try storage.save(profiles[i]) }
    }

    func delete(_ id: UUID) {
        attempt {
            try storage.deleteProfile(id)
            profiles.removeAll { $0.id == id }
            if active == id { activate(profiles.first?.id) }
        }
        saveIndex()
    }

    func resetProgress() {
        profile.resetProgress()
        stats = profile.stats
    }

    func backup(_ id: UUID) -> Data? {
        profiles.first { $0.id == id }.flatMap { try? storage.backup($0) }
    }

    func restore(_ data: Data) throws {
        let p = try storage.restore(data)
        profiles.append(p)
        switchTo(p.id)
    }

    // MARK: Learning

    func finishTutorial() { profile.finishTutorial() }
    func markRead(_ t: Technique) { if !profile.lessonsRead.contains(t) { profile.read(t) } }

    // MARK: Games

    func open(_ game: Game) { playing = GameSession(game: game, app: self) }

    func newGame(_ d: Difficulty) {
        guard preparing == nil else { return }
        preparing = d
        Task {
            let p = await Self.make { Generator.puzzle(d, seed: .random(in: .min ... .max)) }
            preparing = nil
            open(Game(puzzle: p, kind: .classic))
        }
    }

    func openDaily(_ day: DayKey) {
        if let g = games[Game.slot(.daily(day), .easy)] { return open(g) }
        guard preparing == nil else { return }
        preparing = Daily.difficulty(on: day)
        Task {
            let p = await Self.make { Daily.puzzle(on: day) }
            preparing = nil
            open(Game(puzzle: p, kind: .daily(day)))
        }
    }

    nonisolated private static func make(_ work: @escaping @Sendable () -> Puzzle) async -> Puzzle {
        await Task.detached(priority: .userInitiated, operation: work).value
    }

    func save(_ game: Game) {
        guard let active, !game.isSolved, game.isStarted else { return }
        games[game.slot] = game
        attempt { try storage.save(game, for: active) }
    }

    /// Files a solved game and returns any badges it earned.
    func finish(_ game: Game) -> [Badge] {
        guard let active else { return [] }
        let earned = profile.finish(game)
        stats = profile.stats
        games[game.slot] = nil
        storage.deleteGame(game.slot, for: active)
        return earned
    }

    func record(on day: DayKey) -> GameRecord? {
        profile.records.first { $0.kind == .daily(day) }
    }
}
