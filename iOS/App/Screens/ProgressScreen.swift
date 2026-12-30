import SudokuKit
import SwiftUI

struct ProgressScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @State private var page = Page.badges
    @State private var box: BadgeBox?

    enum Page { case badges, stats }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Progress").font(.largeTitle.bold()).padding(.top, 12)
                levelCard
                Picker("Show", selection: $page) {
                    Text("Badges").tag(Page.badges)
                    Text("Stats").tag(Page.stats)
                }
                .pickerStyle(.segmented)
                if page == .badges { badges } else { StatsView() }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .readableWidth(560)
        }
        .background(look.background.ignoresSafeArea())
        .sheet(item: $box) { BadgeBoxScreen(box: $0).themed().presentationDetents([.large]) }
    }

    private var levelCard: some View {
        let l = app.stats.level
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Level \(l.number)").font(.title2.bold())
                Spacer()
                Text("\(app.stats.points) points").foregroundStyle(look.soft).monospacedDigit()
            }
            Meter(value: l.fraction, height: 8)
            Text("\(l.pointsForNext - l.pointsIntoLevel) points to level \(l.number + 1)").font(.footnote).foregroundStyle(look.soft)
        }
        .cardStyle()
    }

    private struct Near: Identifiable {
        var badge: Badge, done: Int
        var id: String { badge.id }
        var fraction: Double { Double(done) / Double(badge.target) }
    }

    /// The unearned badges the player is furthest along with.
    private func closest(_ p: Profile, _ stats: Stats) -> [Near] {
        var out: [Near] = []
        for b in BadgeBoard.all where p.badges[b.id] == nil {
            let done = p.progress(b, stats: stats)
            if done > 0 { out.append(Near(badge: b, done: done)) }
        }
        out.sort { $0.fraction > $1.fraction }
        return Array(out.prefix(3))
    }

    private var badges: some View {
        let p = app.profile, stats = app.stats
        let near = closest(p, stats)
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(p.badges.count) of 81 badges").font(.headline)
                Text("Every badge reveals a number. Earn all 81 to complete the board. Tap a box to see what's in it.")
                    .font(.subheadline).foregroundStyle(look.soft)
            }
            BadgeBoardView(earned: Set(p.badges.keys)) { box = $0 }
            if !near.isEmpty {
                Text("Closest to done").font(.title3.bold())
                VStack(spacing: 14) { ForEach(near) { BadgeRow(badge: $0.badge, done: $0.done, date: nil) } }.cardStyle()
            }
        }
    }
}

struct BadgeBoardView: View {
    @Environment(\.look) private var look
    var earned: Set<String>
    var open: (BadgeBox) -> Void

    var body: some View {
        BoardView(cells: (0..<81).map { c in
            let b = BadgeBoard.badge(at: c)
            return earned.contains(b.id) ? CellLook(digit: b.tier, role: .entry, fill: .same) : CellLook()
        }, label: { _ in "" }, tap: nil)
            .overlay {
                // Boxes with nothing in them yet show what they're for.
                Grid3 { i in
                    let b = BadgeBox.allCases[i]
                    Button { open(b) } label: {
                        Image(systemName: b.symbol)
                            .font(.system(size: 34))
                            .foregroundStyle(look.accent.opacity(0.22))
                            .opacity(b.badges.contains { earned.contains($0.id) } ? 0 : 1)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .accessibilityHidden(true)
        // The same nine boxes by name, in the same places.
        Grid3(spacing: 8) { i in
            let b = BadgeBox.allCases[i], n = b.badges.count { earned.contains($0.id) }
            Button { open(b) } label: {
                VStack(spacing: 4) {
                    Label(b.name, systemImage: b.symbol).labelStyle(StackedLabel()).lineLimit(1).minimumScaleFactor(0.7)
                    Text("\(n) of 9").font(.caption).monospacedDigit().foregroundStyle(look.soft)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .padding(.horizontal, 4)
                .background(look.card, in: .rect(cornerRadius: 10))
            }
            .buttonStyle(PressableButton())
            .accessibilityLabel("\(b.name), \(n) of 9 badges")
        }
    }
}

private struct StackedLabel: LabelStyle {
    @Environment(\.look) private var look
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 4) {
            configuration.icon.font(.system(size: 18)).foregroundStyle(look.accent).frame(height: 24)
            configuration.title.font(.footnote.weight(.semibold))
        }
    }
}

private struct Grid3<Content: View>: View {
    var spacing: CGFloat = 0
    @ViewBuilder var content: (Int) -> Content
    var body: some View {
        VStack(spacing: spacing) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: spacing) { ForEach(0..<3, id: \.self) { c in content(r * 3 + c) } }
            }
        }
    }
}

struct BadgeRow: View {
    @Environment(\.look) private var look
    var badge: Badge
    var done: Int
    var date: Date?

    var body: some View {
        HStack(spacing: 14) {
            Text(verbatim: "\(badge.tier)")
                .font(look.digit(22, .semibold))
                .foregroundStyle(date == nil ? look.soft : look.onAccent)
                .frame(width: 42, height: 42)
                .background(date == nil ? look.accent.opacity(0.1) : look.accent, in: .rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(badge.name).font(.headline)
                Text(badge.detail).font(.subheadline).foregroundStyle(look.soft)
                if let date {
                    Text("Earned \(date.formatted(date: .abbreviated, time: .omitted))").font(.footnote).foregroundStyle(look.accent)
                } else if badge.target > 1 {
                    HStack(spacing: 8) {
                        Meter(value: Double(done) / Double(badge.target), height: 5)
                        Text("\(done) of \(badge.target)").font(.caption).monospacedDigit().foregroundStyle(look.soft).fixedSize()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct BadgeBoxScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @Environment(\.dismiss) private var dismiss
    var box: BadgeBox

    var body: some View {
        let p = app.profile, stats = app.stats
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    ForEach(box.badges) { b in BadgeRow(badge: b, done: p.progress(b, stats: stats), date: p.badges[b.id]) }
                }
                .cardStyle()
                .padding(16)
                .readableWidth(560)
            }
            .background(look.background)
            .navigationTitle(box.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

private struct StatsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look

    var body: some View {
        let s = app.stats
        if s.solved == 0 {
            VStack(alignment: .leading, spacing: 6) {
                Text("No finished puzzles yet").font(.headline)
                Text("Solve one and your times and totals will show up here.").foregroundStyle(look.soft)
            }
            .cardStyle()
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                tile("\(s.solved)", "Puzzles solved")
                tile(Duration.seconds(s.totalTime).formatted(.units(allowed: [.hours, .minutes], width: .narrow)), "Time playing")
                tile("\(s.flawless)", "With no mistakes")
                tile("\(s.unaided)", "With no hints")
            }
            VStack(spacing: 12) {
                row("Level", "Solved", "Best", "Average").font(.footnote.weight(.semibold)).foregroundStyle(look.soft)
                ForEach(Difficulty.allCases.filter { s.row($0).solved > 0 }) { d in
                    let r = s.row(d)
                    Divider()
                    row(d.name, "\(r.solved)", r.best.map(clock) ?? "–", r.average.map(clock) ?? "–")
                }
            }
            .cardStyle()
            Text("Best times count puzzles solved without hints.").font(.footnote).foregroundStyle(look.soft)
        }
    }

    private func row(_ a: String, _ b: String, _ c: String, _ d: String) -> some View {
        HStack {
            Text(a).frame(maxWidth: .infinity, alignment: .leading)
            ForEach([b, c, d].indices, id: \.self) { i in Text([b, c, d][i]).monospacedDigit().frame(width: 66, alignment: .trailing) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }

    private func tile(_ value: String, _ name: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(name).font(.footnote).foregroundStyle(look.soft)
        }
        .accessibilityElement(children: .combine)
        .cardStyle(padding: 14)
    }
}
