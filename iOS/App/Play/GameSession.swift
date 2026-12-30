import SudokuKit
import SwiftUI

/// A game on screen: the saved game plus selection, input mode, hints and the clock.
@Observable
final class GameSession: Identifiable {
    struct Message: Equatable { var text: String; var good: Bool }
    struct Outcome { var score: Score; var badges: [Badge]; var before: Level; var after: Level; var streak: Int }

    let id = UUID()
    private(set) var game: Game
    var selected: Int?
    var notesMode = false
    private(set) var locked: Int?
    private(set) var hint: Hint?
    /// 1 = a nudge, 2 = the full explanation.
    private(set) var hintDepth = 0
    private(set) var pulse = Pulse()
    private(set) var message: Message?
    private(set) var clash: Int?
    /// The last correct entry on a Starter board, tinted green.
    private(set) var justRight: Int?
    private(set) var paused = false
    private(set) var outcome: Outcome?
    var showResults = false
    /// Set when the player asks to see what's wrong on a full board.
    private(set) var revealErrors = false

    private let app: AppModel
    private var runningSince: Date?
    private var ignorePress: Int?

    init(game: Game, app: AppModel) {
        self.game = game
        self.app = app
    }

    var settings: Settings { app.settings }
    var solved: Bool { outcome != nil }

    // MARK: Clock

    func elapsed(at now: Date = .now) -> Double {
        game.elapsed + (runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }
    func startClock() { if !paused, !solved, runningSince == nil { runningSince = .now } }
    func stopClock() {
        game.elapsed = elapsed()
        runningSince = nil
    }
    func setPaused(_ on: Bool) {
        guard !solved else { return }
        if on { stopClock(); paused = true; save() } else { paused = false; startClock() }
    }
    func leave() { stopClock(); save() }

    private func save() {
        if runningSince != nil { stopClock(); startClock() }
        app.save(game)
    }

    // MARK: Drawing

    var checksEntries: Bool { game.alwaysChecks || settings.check == .instant || revealErrors }

    /// The digit whose copies light up.
    var focusDigit: Int? {
        if let locked { return locked }
        guard let selected, game.cells[selected].digit != 0 else { return nil }
        return game.cells[selected].digit
    }

    func looks() -> [CellLook] {
        let conflicts = settings.check == .conflicts ? game.grid.conflicts : []
        let focus = settings.highlightSame ? focusDigit : nil
        var out = (0..<81).map { c -> CellLook in
            let s = game.cells[c]
            var k = CellLook(digit: s.digit, notes: s.notes, role: game.isGiven(c) ? .given : .entry)
            if hint == nil {
                if let selected, settings.highlightPeers, locked == nil, Board.sees(selected, c) { k.fill = .peer }
                if let focus {
                    if s.digit == focus { k.fill = .same }
                    if s.notes.has(focus) { k.marked = DigitSet(focus) }
                }
            }
            if !game.isGiven(c), s.digit != 0, checksEntries ? game.isWrong(c) : conflicts.contains(c) {
                k.role = .wrong
                k.fill = .error
            } else if c == justRight {
                k.role = .right
                k.fill = .right
            }
            if c == clash { k.fill = .error }
            if hint == nil, c == selected, !solved {
                if k.fill == .error || k.fill == .right { k.outlined = true } else { k.fill = .selected }
            }
            return k
        }
        if let hint { paint(hint, on: &out) }
        return out
    }

    private func paint(_ hint: Hint, on out: inout [CellLook]) {
        switch hint {
        case .mistake(let cells):
            if hintDepth > 1 { for c in cells { out[c].role = .wrong; out[c].fill = .error } }
        case .reveal(let m):
            out[m.cell].fill = .hint
        case .step(let step):
            for c in Set(step.units.flatMap(\.cells)) { out[c].fill = .hintUnit }
            guard hintDepth > 1 else { return }
            // Elimination steps are about notes, so write in the ones the explanation relies on.
            if !step.eliminations.isEmpty {
                let g = game.grid
                for c in Set(step.pattern + step.secondary + step.eliminations.map(\.cell)) where out[c].notes.isEmpty {
                    out[c].notes = g.candidates(at: c)
                }
            }
            for c in step.pattern { out[c].fill = .hint; out[c].marked = DigitSet(digits: step.digits) }
            for c in step.secondary { out[c].fill = .hintAlt; out[c].marked = DigitSet(digits: step.digits) }
            for m in step.eliminations { out[m.cell].struck.insert(m.digit) }
            for m in step.placements { out[m.cell].fill = .hint; out[m.cell].digit = m.digit; out[m.cell].role = .hinted }
        }
    }

    func describe(_ c: Int) -> String {
        let s = game.cells[c]
        var text = "Row \(Board.row(c) + 1), column \(Board.column(c) + 1), "
        if s.digit != 0 {
            text += "\(s.digit)"
            if game.isGiven(c) { text += ", given" } else if checksEntries, game.isWrong(c) { text += ", wrong" }
        } else if s.notes.isEmpty { text += "empty" } else {
            text += "notes " + s.notes.digits.map(String.init).joined(separator: " ")
        }
        return text
    }

    // MARK: Input

    func tapCell(_ c: Int) {
        guard !paused, !solved else { return }
        if hint != nil { closeHint() }
        clearMessage()
        if let locked {
            let there = game.cells[c].digit
            if there != 0, there != locked || game.isGiven(c) { self.locked = there; selected = c; return }
            selected = c
            enter(locked, at: c)
        } else {
            selected = selected == c ? nil : c
        }
    }

    func tapDigit(_ d: Int) {
        if ignorePress == d { ignorePress = nil; return }
        ignorePress = nil
        guard !paused, !solved else { return }
        if hint != nil { closeHint() }
        if settings.input == .digitFirst || locked != nil {
            locked = locked == d ? nil : d
            if locked != nil { selected = nil }
        } else if let selected {
            enter(d, at: selected)
        } else {
            // Nothing selected: light up this digit so the tap still does something useful.
            selected = (0..<81).first { game.cells[$0].digit == d }
        }
    }

    /// Holding a key locks it, so each tap on the board places that digit.
    func holdDigit(_ d: Int) {
        guard !paused, !solved else { return }
        ignorePress = d
        locked = d
        selected = nil
        Feedback.shared.play(.note, settings)
    }

    private func enter(_ d: Int, at c: Int) {
        clearMessage()
        guard !game.isGiven(c) else { return }
        if notesMode {
            guard game.cells[c].digit == 0 else { return }
            game.toggleNote(d, at: c)
            Feedback.shared.play(.note, settings)
            return save()
        }
        let removing = game.cells[c].digit == d
        let why = game.whyWrong(d, at: c)
        let units = game.place(d, at: c, cleanNotes: settings.cleanNotes)
        if removing {
            Feedback.shared.play(.erase, settings)
        } else if checksEntries, game.isWrong(c) {
            Feedback.shared.play(.wrong, settings)
            message = Message(text: why.text, good: false)
            clash = why.clash
        } else {
            if game.alwaysChecks { justRight = c; message = Message(text: game.whyRight(d, at: c), good: true) }
            // A finished unit is only celebrated when the player is allowed to know it's right.
            celebrate(checksEntries ? units : [], from: c)
        }
        afterMove()
    }

    private func celebrate(_ units: [SudokuKit.Unit], from c: Int) {
        Feedback.shared.play(units.isEmpty ? .place : .unit, settings)
        guard !units.isEmpty else { return }
        var delays: [Int: Double] = [:]
        for i in Set(units.flatMap(\.cells)) {
            delays[i] = Double(max(abs(Board.row(i) - Board.row(c)), abs(Board.column(i) - Board.column(c)))) * 0.045
        }
        pulse = Pulse(id: pulse.id + 1, delays: delays)
    }

    func erase() {
        guard let selected, !solved else { return }
        clearMessage()
        game.erase(selected)
        Feedback.shared.play(.erase, settings)
        save()
    }
    func undo() { clearMessage(); closeHint(); game.undo(); save() }
    func redo() { clearMessage(); closeHint(); game.redo(); afterMove() }
    func fillNotes() { closeHint(); game.fillNotes(); save() }
    func restart() {
        clearMessage(); closeHint()
        game.restart()
        selected = nil; locked = nil; revealErrors = false
        save()
    }
    func showErrors() { revealErrors = true }

    /// Full, wrong, and the settings say not to point it out unasked.
    var stuckFull: Bool { game.isFull && !game.isSolved && !checksEntries }

    private func clearMessage() { message = nil; clash = nil; justRight = nil }

    func move(_ dr: Int, _ dc: Int) {
        guard !paused, !solved else { return }
        clearMessage()
        let s = selected ?? 40
        selected = selected == nil ? 40 : (Board.row(s) + dr + 9) % 9 * 9 + (Board.column(s) + dc + 9) % 9
    }

    // MARK: Hints

    func askHint() {
        guard !solved, !paused else { return }
        clearMessage()
        hint = game.requestHint()
        hintDepth = 1
        locked = nil
        save()
    }
    func deepenHint() { hintDepth = 2 }
    func closeHint() { hint = nil; hintDepth = 0 }

    func acceptHint() {
        guard let hint else { return }
        let units = game.accept(hint, cleanNotes: settings.cleanNotes)
        switch hint {
        case .step(let s) where s.placements.isEmpty:
            // The board looks the same, so carry straight on to what this unlocks.
            Feedback.shared.play(.note, settings)
            self.hint = game.nextHint()
            hintDepth = 1
            return save()
        case .step(let s): selected = s.placements[0].cell; celebrate(units, from: s.placements[0].cell)
        case .reveal(let m): selected = m.cell; celebrate(units, from: m.cell)
        case .mistake: Feedback.shared.play(.erase, settings)
        }
        closeHint()
        afterMove()
    }

    // MARK: Finishing

    private func afterMove() {
        guard game.isSolved else { return save() }
        stopClock()
        let before = app.stats.level
        let badges = app.finish(game)
        outcome = Outcome(score: Score(game), badges: badges, before: before, after: app.stats.level,
                          streak: app.stats.streak(today: .today))
        locked = nil
        let origin = selected ?? 40
        pulse = Pulse(id: pulse.id + 1, delays: Dictionary(uniqueKeysWithValues: (0..<81).map {
            ($0, hypot(Double(Board.row($0) - Board.row(origin)), Double(Board.column($0) - Board.column(origin))) * 0.07)
        }))
        Feedback.shared.play(.win, settings)
        Task {
            try? await Task.sleep(for: .seconds(1.3))
            showResults = true
            if !badges.isEmpty { Feedback.shared.play(.badge, settings) }
        }
    }
}
