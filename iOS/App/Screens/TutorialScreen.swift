import SudokuKit
import SwiftUI

/// Hands-on lesson for people who have never played. Every step can be skipped.
struct TutorialScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @State private var index = 0
    @State private var done = false
    @State private var picked: Int?
    @State private var notes = DigitSet()
    @State private var message: String?
    @State private var clash: Int?

    private var page: Tutorial.Step { Tutorial.steps[index] }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if index > 0 {
                    Button { go(index - 1) } label: { Image(systemName: "chevron.left").font(.headline).frame(width: 44, height: 44) }
                        .accessibilityLabel("Back")
                } else { Color.clear.frame(width: 44, height: 44) }
                Spacer()
                HStack(spacing: 5) {
                    ForEach(Tutorial.steps.indices, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 2).fill(i <= index ? look.accent : look.accent.opacity(0.2)).frame(width: 14, height: 5)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Step \(index + 1) of \(Tutorial.steps.count)")
                Spacer()
                Button("Skip") { app.showTutorial = false }.buttonStyle(TextButton())
            }
            .padding(.horizontal, 12)

            GeometryReader { g in
                let wide = g.size.width > g.size.height
                let layout = wide ? AnyLayout(HStackLayout(spacing: 28)) : AnyLayout(VStackLayout(spacing: 16))
                layout {
                    if !wide { words }
                    BoardView(cells: cells(), label: describe) { tap($0) }
                        .frame(maxWidth: 520, maxHeight: wide ? .infinity : min(520, g.size.height * 0.55))
                        .layoutPriority(1)
                    VStack(spacing: 14) {
                        if wide { words }
                        response
                        Spacer(minLength: 0)
                        bottom
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .frame(maxWidth: wide ? .infinity : 560)
                .frame(maxWidth: .infinity)
            }
        }
        // Words, board and keys share one screen without scrolling.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    // MARK: Pieces

    private var words: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(page.title).font(.title.bold())
            Text(page.text).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var response: some View {
        if let text = done ? page.praise : message, !text.isEmpty {
            Label(text, systemImage: done ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(done ? look.success : look.error)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var bottom: some View {
        switch page.task {
        case _ where done: Button("Next") { go(index + 1) }.buttonStyle(PrimaryButton())
        case .read where index == Tutorial.steps.count - 1:
            Button("Play a Starter puzzle") { finish(); app.newGame(.starter) }.buttonStyle(PrimaryButton())
            Button("Go to the main screen") { finish() }.buttonStyle(TextButton())
        case .read: Button("Next") { go(index + 1) }.buttonStyle(PrimaryButton())
        case .enter: NumberPad(columns: 9, keyHeight: 54) { enter($0) }
        case .note: NumberPad(columns: 9, keyHeight: 54, notes: true) { note($0) }
        case .find: EmptyView()
        }
    }

    private func finish() {
        app.finishTutorial()
        app.showTutorial = false
    }

    private func go(_ i: Int) {
        withAnimation(.easeInOut(duration: 0.2)) {
            index = i; done = false; picked = nil; notes = []; message = nil; clash = nil
        }
    }

    private func succeed() {
        message = nil; clash = nil
        withAnimation(.snappy) { done = true }
        Feedback.shared.play(.unit, app.settings)
        AccessibilityNotification.Announcement(page.praise).post()
    }

    private func fail(_ text: String, clash: Int?) {
        message = text
        self.clash = clash
        Feedback.shared.play(.wrong, app.settings)
        AccessibilityNotification.Announcement(text).post()
    }

    private func enter(_ d: Int) {
        guard case .enter(let c) = page.task, !done else { return }
        picked = d
        if d == Tutorial.answer[c] { return succeed() }
        let unit = page.units[0]
        fail("There's already a \(d) in this \(["row", "column", "box"][unit.index / 9]).", clash: unit.cells.first { $0 != c && Tutorial.answer[$0] == d })
    }

    private func note(_ d: Int) {
        guard case .note(_, let goal) = page.task, !done else { return }
        guard goal.has(d) else { return fail("\(d) can't go here. It's already in this cell's row, column or box.", clash: nil) }
        message = nil
        notes.toggle(d)
        Feedback.shared.play(.note, app.settings)
        if notes == goal { succeed() }
    }

    private func tap(_ c: Int) {
        guard case .find(let digit, let cell) = page.task, !done else { return }
        if c == cell { return succeed() }
        if Board.box(c) != Board.box(cell) { return fail("Look inside the shaded box.", clash: nil) }
        if Tutorial.clues[c] != 0 { return fail("That cell already has a number.", clash: nil) }
        let seen = Board.peers[c].first { Tutorial.clues[$0] == digit }
        fail("That cell's \(seen.map { Board.row($0) == Board.row(c) } == true ? "row" : "column") already has a \(digit).", clash: seen)
    }

    private func cells() -> [CellLook] {
        var out: [CellLook]
        switch page.task {
        case .read: out = (0..<81).map { CellLook(digit: index == 0 ? Tutorial.answer[$0] : Tutorial.clues[$0]) }
        case .enter: out = (0..<81).map { CellLook(digit: page.task == .enter(cell: $0) ? 0 : Tutorial.answer[$0]) }
        case .find, .note: out = (0..<81).map { CellLook(digit: Tutorial.clues[$0]) }
        }
        for u in page.units { for c in u.cells { out[c].fill = .hintUnit } }
        switch page.task {
        case .read: break
        case .enter(let c):
            out[c].fill = done ? .right : picked == nil ? .selected : .error
            if let picked { out[c].digit = picked; out[c].role = done ? .right : .wrong }
        case .find(let digit, let cell):
            for c in 0..<81 where Tutorial.clues[c] == digit { out[c].fill = .same }
            if done { out[cell] = CellLook(digit: digit, role: .right, fill: .right) }
        case .note(let c, _):
            out[c].fill = .selected
            out[c].notes = notes
        }
        if let clash { out[clash].fill = .error }
        return out
    }

    private func describe(_ c: Int) -> String {
        let k = cells()[c]
        return "\(Board.name(c)), \(k.digit == 0 ? "empty" : "\(k.digit)")"
    }
}
