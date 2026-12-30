import SudokuKit
import SwiftUI

struct LearnScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Learn").font(.largeTitle.bold()).padding(.top, 12)
                    VStack(alignment: .leading, spacing: 12) {
                        Text(app.profile.tutorialDone ? "How to play" : "New to sudoku?").font(.title3.bold())
                        Text("A two-minute lesson where you place the numbers yourself.").foregroundStyle(look.soft)
                        Button(app.profile.tutorialDone ? "Play it again" : "Start the tutorial") { app.showTutorial = true }
                            .buttonStyle(PrimaryButton())
                    }
                    .cardStyle()
                    ForEach(Difficulty.allCases) { d in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(d.name).font(.title3.bold())
                            VStack(spacing: 0) {
                                let list = Technique.allCases.filter { $0.difficulty == d }
                                ForEach(list) { t in
                                    if t != list.first { Divider().padding(.leading, 14) }
                                    NavigationLink(value: t) { row(t) }.buttonStyle(PressableButton())
                                }
                            }
                            .background(look.card, in: .rect(cornerRadius: 14))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .readableWidth()
            }
            .background(look.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Technique.self) { LessonScreen(technique: $0) }
        }
    }

    private func row(_ t: Technique) -> some View {
        let read = app.profile.lessonsRead.contains(t)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(t.name).font(.headline)
                Text(t.summary).font(.subheadline).foregroundStyle(look.soft)
            }
            Spacer(minLength: 8)
            if read { Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(look.success).accessibilityLabel("Read") }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(look.soft).accessibilityHidden(true)
        }
        .padding(14)
    }
}

/// Explains one technique on a real position, in three taps.
struct LessonScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    var technique: Technique
    @State private var stage = 0

    var body: some View {
        let example = LessonExample(technique)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(technique.lesson).lineSpacing(3)
                if let example {
                    BoardView(cells: cells(example), label: { describe($0, example) }, tap: nil)
                        .frame(maxWidth: 460)
                        .frame(maxWidth: .infinity)
                    Text(caption(example)).font(.subheadline).frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
                    Button(["Show the pattern", "Show the result", "Start over"][stage]) {
                        withAnimation(.easeInOut(duration: 0.25)) { stage = (stage + 1) % 3 }
                        if stage == 2 { app.markRead(technique) }
                    }
                    .buttonStyle(PrimaryButton())
                }
            }
            .padding(16)
            .readableWidth(560)
        }
        .background(look.background.ignoresSafeArea())
        .navigationTitle(technique.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func caption(_ e: LessonExample) -> String {
        switch stage {
        case 0: "Here's a real position. \(e.step.nudge)"
        case 1: e.step.explanation
        default: e.step.placements.first.map { "So \(Board.name($0.cell)) is \($0.digit)." } ?? "The crossed-out notes can go."
        }
    }

    private func cells(_ e: LessonExample) -> [CellLook] {
        let step = e.step
        // Singles are found by scanning, so notes would only get in the way.
        let showNotes = technique.rank >= Technique.nakedSingle.rank
        var out = (0..<81).map { c in
            CellLook(digit: e.grid[c], notes: showNotes && e.grid[c] == 0 ? e.notes[c] : [], role: .given)
        }
        guard stage > 0 else { return out }
        if technique != .nakedSingle { for c in step.units.flatMap(\.cells) { out[c].fill = .hintUnit } }
        if technique == .hiddenSingle, let d = step.digits.first {
            // Light up the digits that rule the other cells out.
            for c in 0..<81 where e.grid[c] == d { out[c].fill = .same }
        }
        for c in step.pattern { out[c].fill = .hint; out[c].marked = DigitSet(digits: step.digits) }
        for c in step.secondary { out[c].fill = .hintAlt; out[c].marked = DigitSet(digits: step.digits) }
        guard stage > 1 else { return out }
        for m in step.eliminations { out[m.cell].struck.insert(m.digit) }
        for m in step.placements { out[m.cell].digit = m.digit; out[m.cell].role = .right }
        return out
    }

    private func describe(_ c: Int, _ e: LessonExample) -> String {
        let place = Board.name(c)
        if stage == 2, let m = e.step.placements.first(where: { $0.cell == c }) { return "\(place), \(m.digit), placed" }
        if e.grid[c] != 0 { return "\(place), \(e.grid[c])" }
        let part = stage > 0 && (e.step.pattern + e.step.secondary).contains(c) ? ", part of the pattern" : ""
        return "\(place), notes \(e.notes[c].digits.map(String.init).joined(separator: " "))\(part)"
    }
}
