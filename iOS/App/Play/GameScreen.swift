import SudokuKit
import SwiftUI

struct GameScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @Environment(\.scenePhase) private var phase
    @Bindable var session: GameSession
    @State private var confirmRestart = false
    @State private var showSettings = false
    @State private var lesson: Technique?
    @FocusState private var focused: Bool

    var body: some View {
        GeometryReader { g in
            let wide = g.size.width > g.size.height
            VStack(spacing: 0) {
                topBar
                if wide {
                    HStack(spacing: 24) {
                        board
                        VStack(spacing: 12) {
                            Spacer(minLength: 0)
                            controls(padColumns: 3, keyHeight: min(76, (g.size.height - 230) / 3))
                            Spacer(minLength: 0)
                        }
                        .frame(width: min(380, g.size.width * 0.4))
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                } else {
                    // The board gets the full width; the pad takes whatever height is left.
                    let boardSide = min(g.size.width - 16, 760, g.size.height - (g.size.width > 600 ? 360 : 300))
                    let room = g.size.height - boardSide - 210
                    let roomy = room > 150
                    board.frame(width: boardSide, height: boardSide)
                    Spacer(minLength: 8)
                    controls(padColumns: roomy ? 3 : 9, keyHeight: roomy ? min(64, room / 3 - 4) : 56)
                        .frame(maxWidth: 560)
                        .padding(.horizontal, 12)
                    Spacer(minLength: 8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onKeyPress(action: key)
        .onAppear {
            session.startClock()
            focused = true
            UIApplication.shared.isIdleTimerDisabled = app.settings.keepAwake
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: phase) { _, new in
            if new == .active { session.startClock() } else { session.leave() }
        }
        .onChange(of: showSettings || lesson != nil) { _, covered in
            if covered { session.leave() } else { session.startClock() }
        }
        .confirmationDialog("Start this puzzle over?", isPresented: $confirmRestart, titleVisibility: .visible) {
            Button("Clear the board", role: .destructive) { session.restart() }
        } message: {
            Text("Your entries and notes will be cleared. The clock keeps going.")
        }
        .sheet(isPresented: $showSettings) { SettingsScreen().themed() }
        .sheet(item: $lesson) { t in
            NavigationStack {
                LessonScreen(technique: t)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { lesson = nil } } }
            }
            .themed()
        }
        .overlay {
            if session.showResults {
                ResultsScreen(session: session)
                    .background(look.background.ignoresSafeArea())
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: session.showResults)
    }

    // MARK: Pieces

    private var topBar: some View {
        HStack(spacing: 4) {
            Button { session.leave(); app.playing = nil } label: { barIcon("chevron.down") }
                .accessibilityLabel("Close and save")
            Spacer()
            VStack(spacing: 1) {
                Text(title).font(.headline)
                HStack(spacing: 8) {
                    if app.settings.showTimer {
                        TimelineView(.periodic(from: .now, by: 1)) { t in
                            Text(clock(session.elapsed(at: t.date))).monospacedDigit()
                        }
                        .accessibilityLabel("Time")
                    }
                    if session.checksEntries, session.game.mistakes > 0 {
                        Text(session.game.mistakes == 1 ? "1 mistake" : "\(session.game.mistakes) mistakes")
                    }
                }
                .font(.footnote)
                .foregroundStyle(look.soft)
            }
            Spacer()
            Button { session.setPaused(!session.paused) } label: { barIcon(session.paused ? "play.fill" : "pause.fill") }
                .accessibilityLabel(session.paused ? "Resume" : "Pause")
                .disabled(session.solved)
        }
        .overlay(alignment: .trailing) {
            Menu {
                Button("Fill in all notes", systemImage: "square.grid.3x3.square") { session.fillNotes() }
                ShareLink(item: session.game.puzzle.clues.string) { Label("Share puzzle", systemImage: "square.and.arrow.up") }
                Button("Settings", systemImage: "gearshape") { showSettings = true }
                Button("Start over", systemImage: "arrow.counterclockwise", role: .destructive) { confirmRestart = true }
            } label: { barIcon("ellipsis") }
                .accessibilityLabel("More")
                .disabled(session.solved || session.paused)
                .padding(.trailing, 44)
        }
        .padding(.horizontal, 8)
        .frame(height: 52)
        // The board needs the room, and these labels sit in fixed space around it.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func barIcon(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44).contentShape(.rect)
    }

    private var title: String {
        switch session.game.kind {
        case .classic: session.game.puzzle.difficulty.name
        case .daily(let d): "Daily, \(d.formatted("MMMd"))"
        case .custom: "Your puzzle"
        }
    }

    private var board: some View {
        BoardView(cells: session.looks(), pulse: session.pulse, label: session.describe) { session.tapCell($0) }
            .opacity(session.paused ? 0 : 1)
            .accessibilityHidden(session.paused)
            .overlay {
                if session.paused {
                    Button { session.setPaused(false) } label: {
                        VStack(spacing: 10) {
                            Image(systemName: "play.fill").font(.largeTitle)
                            Text("Paused").font(.headline)
                            Text("Tap to keep playing").font(.subheadline).foregroundStyle(look.soft)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(look.card, in: .rect(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }
    }

    @ViewBuilder private func controls(padColumns: Int, keyHeight: CGFloat) -> some View {
        if let hint = session.hint {
            HintPanel(hint: hint, session: session) { lesson = $0 }
        } else {
            VStack(spacing: 10) {
                status.lineLimit(2).minimumScaleFactor(0.6).frame(height: 40).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                tools.dynamicTypeSize(...DynamicTypeSize.xLarge)
                NumberPad(columns: padColumns, keyHeight: max(38, keyHeight), notes: session.notesMode, locked: session.locked,
                          remaining: remainingCount,
                          press: { session.tapDigit($0) }, hold: { session.holdDigit($0) })
            }
            .disabled(session.paused || session.solved)
            .opacity(session.paused ? 0.4 : 1)
        }
    }

    private var remainingCount: ((Int) -> Int)? {
        guard app.settings.showRemaining else { return nil }
        let game = session.game, checked = session.checksEntries
        return { game.remaining($0, ignoringWrong: checked) }
    }

    @ViewBuilder private var status: some View {
        if let m = session.message {
            Label(m.text, systemImage: m.good ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(m.good ? look.success : look.error)
                .multilineTextAlignment(.center)
                .onAppear { AccessibilityNotification.Announcement(m.text).post() }
                .id(m.text)
        } else if session.stuckFull {
            HStack {
                Text("The board is full, but something's off.").font(.subheadline)
                Button("Show me") { session.showErrors() }.font(.subheadline).buttonStyle(TextButton())
            }
        } else if let d = session.locked {
            Text("Tap cells to \(session.notesMode ? "note" : "place") \(d). Tap \(d) again to stop.")
                .font(.subheadline).foregroundStyle(look.soft)
        } else if session.game.alwaysChecks, !session.game.isStarted {
            Text("Find a row, column or box. Which number is missing?")
                .font(.subheadline).foregroundStyle(look.soft).multilineTextAlignment(.center)
        }
    }

    private var tools: some View {
        HStack(spacing: 0) {
            tool("Undo", "arrow.uturn.backward", enabled: session.game.canUndo) { session.undo() }
                .keyboardShortcut("z", modifiers: .command)
            tool("Redo", "arrow.uturn.forward", enabled: session.game.canRedo) { session.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
            tool("Erase", "eraser", enabled: canErase) { session.erase() }
            tool("Notes", session.notesMode ? "pencil.circle.fill" : "pencil", on: session.notesMode) { session.notesMode.toggle() }
            tool("Hint", "lightbulb") { session.askHint() }
        }
    }

    private var canErase: Bool {
        session.selected.map { !session.game.isGiven($0) && session.game.cells[$0] != CellState() } ?? false
    }

    private func tool(_ name: LocalizedStringKey, _ icon: String, enabled: Bool = true, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 20)).frame(height: 24)
                Text(name).font(.caption)
            }
            .foregroundStyle(on ? look.accent : look.ink)
            .fontWeight(on ? .bold : .regular)
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(PressableButton())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func key(_ press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .upArrow: session.move(-1, 0)
        case .downArrow: session.move(1, 0)
        case .leftArrow: session.move(0, -1)
        case .rightArrow: session.move(0, 1)
        case .delete, .deleteForward: session.erase()
        case .escape: session.closeHint()
        case "n": session.notesMode.toggle()
        case "h": session.askHint()
        default:
            guard press.modifiers.isEmpty || press.modifiers == .numericPad,
                  let d = Int(press.characters), (1...9).contains(d) else { return .ignored }
            session.tapDigit(d)
        }
        return .handled
    }
}

struct HintPanel: View {
    @Environment(\.look) private var look
    var hint: Hint
    var session: GameSession
    var openLesson: (Technique) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(title, systemImage: "lightbulb.fill").font(.headline)
                Spacer()
                Button { session.closeHint() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).frame(width: 36, height: 36).contentShape(.rect)
                }
                .accessibilityLabel("Close hint")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(text).font(.body).fixedSize(horizontal: false, vertical: true)
                    if case .step(let s) = hint, session.hintDepth > 1 {
                        Button("How \(s.technique.name) works", systemImage: "book") { openLesson(s.technique) }
                            .font(.subheadline).buttonStyle(TextButton())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 170)
            if session.hintDepth == 1, !isReveal {
                Button("Show me") { withAnimation(.snappy) { session.deepenHint() } }.buttonStyle(PrimaryButton())
            } else {
                Button(action) { session.acceptHint() }.buttonStyle(PrimaryButton())
            }
        }
        .cardStyle()
    }

    private var isReveal: Bool { if case .reveal = hint { true } else { false } }

    private var title: String {
        switch hint {
        case .mistake: "Check your work"
        case .reveal: "This one's tough"
        case .step(let s): s.technique.name
        }
    }
    private var text: String {
        switch hint {
        case .mistake(let c):
            session.hintDepth == 1
                ? (c.count == 1 ? "One of your numbers doesn't belong. Can you find it?" : "\(c.count) of your numbers don't belong. Can you find them?")
                : (c.count == 1 ? "This number is wrong. Clear it before going on." : "These numbers are wrong. Clear them before going on.")
        case .reveal(let m):
            "This puzzle needs a technique beyond the ones in Learn. The digit in \(Board.name(m.cell)) is \(m.digit)."
        case .step(let s): session.hintDepth == 1 ? s.nudge : s.explanation
        }
    }
    private var action: String {
        switch hint {
        case .mistake(let c): c.count == 1 ? "Clear it" : "Clear them"
        case .reveal(let m): "Place \(m.digit)"
        case .step(let s):
            if let m = s.placements.first { "Place \(m.digit)" } else if session.game.hintTouchesNotes(s) { "Remove notes" } else { "Got it, what's next?" }
        }
    }
}
