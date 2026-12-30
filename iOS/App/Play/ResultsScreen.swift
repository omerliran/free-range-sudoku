import SudokuKit
import SwiftUI

struct ResultsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    var session: GameSession
    @State private var fraction = 0.0

    private var game: Game { session.game }
    private var level: Difficulty { game.puzzle.difficulty }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 6) {
                        Text("Solved").font(.largeTitle.bold())
                        Text("\(level.name) in \(clock(game.elapsed))").foregroundStyle(look.soft)
                    }
                    .padding(.vertical, 24)

                    if let o = session.outcome {
                        if !o.score.lines.isEmpty { points(o) } else if game.kind == .custom {
                            Text("Puzzles you type in don't earn points, but they do count toward a badge.")
                                .font(.subheadline).foregroundStyle(look.soft).cardStyle()
                        } else {
                            Text("Hints filled in this whole board, so there are no points this time.")
                                .font(.subheadline).foregroundStyle(look.soft).cardStyle()
                        }
                        if game.kind.day == .today, o.streak > 0 {
                            Label(o.streak == 1 ? "Daily solved. Your streak starts today." : "\(o.streak) days in a row", systemImage: "flame.fill")
                                .font(.headline).cardStyle()
                        }
                        ForEach(o.badges) { b in
                            HStack(spacing: 14) {
                                Text(verbatim: "\(b.tier)")
                                    .font(look.digit(28, .semibold)).foregroundStyle(look.onAccent)
                                    .frame(width: 48, height: 48).background(look.accent, in: .rect(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("New badge: \(b.name)").font(.headline)
                                    Text(b.detail).font(.subheadline).foregroundStyle(look.soft)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .cardStyle()
                        }
                    }
                }
                .padding(.horizontal, 20)
                .readableWidth(520)
            }
            VStack(spacing: 10) {
                if game.kind == .classic {
                    Button("Another \(level.name) puzzle") { next(level) }.buttonStyle(PrimaryButton())
                    if game.mistakes == 0, game.hints == 0, level < .master {
                        let up = Difficulty.allCases[level.level + 1]
                        Button("Try \(up.name)") { next(up) }.buttonStyle(SecondaryButton())
                    }
                    Button("Done") { app.playing = nil }.buttonStyle(TextButton())
                } else {
                    Button("Done") { app.playing = nil }.buttonStyle(PrimaryButton())
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .readableWidth(520)
        }
    }

    private func next(_ d: Difficulty) {
        // An unfinished game at that level comes first, so it's never overwritten.
        if let g = app.games[Game.slot(.classic, d)] { app.open(g) } else { app.newGame(d) }
    }

    private func points(_ o: GameSession.Outcome) -> some View {
        VStack(spacing: 12) {
            ForEach(o.score.lines) { l in
                HStack { Text(l.label); Spacer(); Text("+\(l.points)").monospacedDigit() }.foregroundStyle(look.soft)
            }
            Divider()
            HStack { Text("Points"); Spacer(); Text("\(o.score.total)").monospacedDigit() }.font(.title3.bold())
            VStack(alignment: .leading, spacing: 6) {
                Meter(value: fraction, height: 8)
                HStack {
                    Text(o.after.number > o.before.number ? "You reached level \(o.after.number)" : "Level \(o.after.number)").fontWeight(.semibold)
                    Spacer()
                    Text("\(o.after.pointsForNext - o.after.pointsIntoLevel) to level \(o.after.number + 1)").foregroundStyle(look.soft)
                }
                .font(.footnote)
            }
            .padding(.top, 4)
        }
        .cardStyle()
        .onAppear {
            fraction = o.after.number > o.before.number ? 0 : o.before.fraction
            withAnimation(.easeOut(duration: 0.9).delay(0.3)) { fraction = o.after.fraction }
        }
    }
}
