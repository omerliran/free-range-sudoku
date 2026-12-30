import SudokuKit
import SwiftUI

struct DailyScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @State private var month = Month(.today)
    @State private var selected = DayKey.today

    struct Month: Equatable, Comparable {
        var year: Int, month: Int
        init(_ d: DayKey) { year = d.ymd.year; month = d.ymd.month }
        var first: DayKey { DayKey(year: year, month: month, day: 1) }
        func adding(_ n: Int) -> Month {
            var m = self
            let i = m.year * 12 + m.month - 1 + n
            m.year = i / 12; m.month = i % 12 + 1
            return m
        }
        var days: [DayKey] { (0..<(adding(1).first.ordinal - first.ordinal)).map { first.adding($0) } }
        static func < (a: Self, b: Self) -> Bool { a.first < b.first }
    }

    var body: some View {
        let today = DayKey.today, stats = app.stats
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Daily").font(.largeTitle.bold()).padding(.top, 12)
                HStack(spacing: 12) {
                    tile("\(stats.streak(today: today))", "Current streak")
                    tile("\(stats.bestStreak)", "Best streak")
                    tile("\(stats.dailyDays.count)", "Dailies solved")
                }
                .fixedSize(horizontal: false, vertical: true)
                calendar(today: today, stats: stats)
                DailyCard(day: selected)
                Text("Everyone gets the same puzzle each day. You can catch up on older ones any time, but only a puzzle solved on its own day adds to your streak.")
                    .font(.footnote).foregroundStyle(look.soft)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .readableWidth(560)
        }
        .background(look.background.ignoresSafeArea())
    }

    private func tile(_ value: String, _ name: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title.bold()).monospacedDigit()
            Text(name).font(.caption).foregroundStyle(look.soft)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .combine)
        .cardStyle(padding: 12)
    }

    private func calendar(today: DayKey, stats: Stats) -> some View {
        let start = Calendar.current.firstWeekday // 1 = Sunday
        let lead = (month.first.weekday + 1 - (start - 1) + 7) % 7
        let symbols = Calendar.current.veryShortWeekdaySymbols
        return VStack(spacing: 10) {
            HStack {
                Button { month = month.adding(-1) } label: { arrow("chevron.left") }
                    .accessibilityLabel("Previous month")
                    .disabled(month <= Month(Daily.firstDay))
                Spacer()
                Text(month.first.formatted("MMMMy")).font(.headline)
                Spacer()
                Button { month = month.adding(1) } label: { arrow("chevron.right") }
                    .accessibilityLabel("Next month")
                    .disabled(month >= Month(today))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    Text(symbols[(i + start - 1) % 7]).font(.caption.weight(.semibold)).foregroundStyle(look.soft).accessibilityHidden(true)
                }
                ForEach(0..<lead, id: \.self) { i in Color.clear.id("lead\(i)") }
                ForEach(month.days, id: \.self) { d in dayCell(d, today: today, stats: stats) }
            }
        }
        .cardStyle(padding: 12)
    }

    private func arrow(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 16, weight: .bold)).frame(width: 44, height: 36).contentShape(.rect)
    }

    private func dayCell(_ d: DayKey, today: DayKey, stats: Stats) -> some View {
        let done = stats.dailyDays.contains(d), onTime = stats.streakDays.contains(d)
        let started = app.games[Game.slot(.daily(d), .easy)] != nil
        let open = d <= today && d >= Daily.firstDay
        return Button { selected = d } label: {
            Text(verbatim: "\(d.ymd.day)")
                .font(.body.weight(d == today ? .bold : .regular)).monospacedDigit()
                .foregroundStyle(onTime ? look.onAccent : !open ? look.soft.opacity(0.5) : done ? look.accent : look.ink)
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(onTime ? look.accent : done ? look.accent.opacity(0.16) : .clear, in: .rect(cornerRadius: 8))
                .overlay(alignment: .bottom) {
                    if started { Capsule().fill(look.accent).frame(width: 14, height: 3).padding(.bottom, 4) }
                }
                .overlay {
                    if d == selected { RoundedRectangle(cornerRadius: 8).inset(by: -1).strokeBorder(look.ink, lineWidth: 2) }
                }
        }
        .buttonStyle(PressableButton())
        .disabled(!open)
        .accessibilityLabel("\(d.formatted("MMMMd")), \(Daily.difficulty(on: d).name)\(done ? ", solved" : started ? ", started" : "")")
        .accessibilityAddTraits(d == selected ? .isSelected : [])
    }
}
