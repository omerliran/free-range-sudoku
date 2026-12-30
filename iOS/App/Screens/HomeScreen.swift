import SudokuKit
import SwiftUI

struct HomeScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @State private var sheet: Sheet?
    @State private var resume: Difficulty?

    enum Sheet: Identifiable { case profiles, settings, editor; var id: Self { self } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                DailyCard(day: .today)
                Text("Levels").font(.title3.bold()).padding(.top, 8)
                VStack(spacing: 0) {
                    ForEach(Difficulty.allCases) { d in
                        if d != .starter { Divider().padding(.leading, 66) }
                        levelRow(d)
                    }
                }
                .background(look.card, in: .rect(cornerRadius: 14))
                editorRow
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .readableWidth()
        }
        .background(look.background.ignoresSafeArea())
        .sheet(item: $sheet) { s in
            Group {
                switch s {
                case .profiles: ProfilesScreen()
                case .settings: SettingsScreen()
                case .editor: EditorScreen()
                }
            }
            .themed()
        }
        .confirmationDialog("You have an unfinished \(resume?.name ?? "") puzzle", isPresented: Binding { resume != nil } set: { if !$0 { resume = nil } }, titleVisibility: .visible, presenting: resume) { d in
            Button("Continue") { if let g = app.games[Game.slot(.classic, d)] { app.open(g) } }
            Button("Start a new one", role: .destructive) { app.newGame(d) }
        } message: { _ in
            Text("Starting a new one replaces it once you make a move.")
        }
    }

    private var header: some View {
        let level = app.stats.level
        return HStack(spacing: 12) {
            Button { sheet = .profiles } label: {
                HStack(spacing: 12) {
                    AvatarView(avatar: app.profile.avatar, size: 46)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(app.profile.name).font(.headline).lineLimit(1)
                        HStack(spacing: 8) {
                            Text("Level \(level.number)").font(.footnote).foregroundStyle(look.soft).fixedSize()
                            Meter(value: level.fraction).frame(maxWidth: 120)
                        }
                    }
                }
            }
            .buttonStyle(PressableButton())
            .accessibilityLabel("\(app.profile.name), level \(level.number)")
            .accessibilityHint("Switch or edit profiles")
            Spacer()
            Button { sheet = .settings } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 20)).frame(width: 44, height: 44).contentShape(.rect)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.top, 12)
    }

    private func levelRow(_ d: Difficulty) -> some View {
        let saved = app.games[Game.slot(.classic, d)], solved = app.stats.row(d).solved
        return Button {
            if saved != nil { resume = d } else { app.newGame(d) }
        } label: {
            HStack(spacing: 14) {
                LevelGlyph(difficulty: d)
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.name).font(.headline)
                    Text(d.summary).font(.subheadline).foregroundStyle(look.soft)
                }
                Spacer(minLength: 8)
                if app.preparing == d {
                    ProgressView()
                } else if let saved {
                    VStack(alignment: .trailing, spacing: 5) {
                        Text("Continue").font(.footnote.weight(.semibold)).foregroundStyle(look.accent)
                        Meter(value: saved.progress, height: 5).frame(width: 60)
                    }
                } else if solved > 0 {
                    Text("\(solved) solved").font(.footnote).foregroundStyle(look.soft)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .buttonStyle(PressableButton())
    }

    private var editorRow: some View {
        Button {
            if let g = app.games["custom"] { app.open(g) } else { sheet = .editor }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "keyboard").font(.system(size: 20)).foregroundStyle(look.accent).frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Type in a puzzle").font(.headline)
                    Text(app.games["custom"] == nil ? "From a newspaper, book or friend" : "Continue your puzzle").font(.subheadline).foregroundStyle(look.soft)
                }
            }
            .cardStyle(padding: 14)
        }
        .buttonStyle(PressableButton())
        .contextMenu {
            if app.games["custom"] != nil { Button("Type in a different puzzle", systemImage: "plus") { sheet = .editor } }
        }
    }
}

/// One day's puzzle: its level, a picture of its clues, and whether it's done.
struct DailyCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    var day: DayKey
    @State private var clues: [Bool]?

    var body: some View {
        let record = app.record(on: day), saved = app.games[Game.slot(.daily(day), .easy)]
        let level = Daily.difficulty(on: day), streak = app.stats.streak(today: .today)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(day == .today ? "Today's puzzle" : day.formatted("MMMMd")).font(.title2.bold())
                    Text(day == .today ? "\(day.formatted("EEEMMMd")), \(level.name)" : level.name).foregroundStyle(look.soft)
                    if day == .today, streak > 0 {
                        Label("\(streak)-day streak", systemImage: "flame.fill").font(.subheadline.weight(.semibold)).padding(.top, 2)
                    }
                    if let record {
                        Label("Solved in \(clock(record.elapsed)), \(record.points) points", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(look.success).padding(.top, 2)
                    }
                }
                Spacer(minLength: 0)
                MiniBoard(filled: clues ?? Array(repeating: false, count: 81), size: 84)
            }
            if record == nil {
                Button { app.openDaily(day) } label: {
                    if app.preparing != nil && app.preparing == level && saved == nil { ProgressView().tint(look.onAccent) } else {
                        Text(saved == nil ? "Play" : "Continue")
                    }
                }
                .buttonStyle(PrimaryButton())
            }
        }
        .cardStyle()
        .task(id: day) {
            let d = day
            clues = await Task.detached { Daily.puzzle(on: d).clues.cells.map { $0 != 0 } }.value
        }
    }
}
