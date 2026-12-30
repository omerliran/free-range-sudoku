import SudokuKit
import SwiftUI

/// Type or paste a puzzle from somewhere else.
struct EditorScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.look) private var look
    @Environment(\.dismiss) private var dismiss
    @State private var grid = SudokuKit.Grid()
    @State private var selected: Int? = 0
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Text("Enter the printed numbers. After each one, the next cell is selected for you.")
                        .font(.subheadline).foregroundStyle(look.soft).frame(maxWidth: .infinity, alignment: .leading)
                    BoardView(cells: cells, label: { "\(Board.name($0)), \(grid[$0] == 0 ? "empty" : "\(grid[$0])")" }) { selected = $0 }
                        .frame(maxWidth: 460)
                    if let problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(look.error)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    NumberPad(columns: 9, keyHeight: 50) { put($0) }
                    HStack(spacing: 10) {
                        Button("Blank") { put(0) }.buttonStyle(SecondaryButton())
                        PasteButton(payloadType: String.self) { text in
                            Task { @MainActor in paste(text.first ?? "") }
                        }
                        .buttonBorderShape(.roundedRectangle(radius: 12))
                        .frame(minHeight: 50)
                    }
                    Button("Check and play", action: play).buttonStyle(PrimaryButton()).disabled(grid.clueCount == 0)
                }
                .padding(16)
                .readableWidth(560)
            }
            .background(look.background)
            .navigationTitle("Type in a puzzle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Clear") { grid = .init(); selected = 0; problem = nil }.disabled(grid.clueCount == 0) }
            }
        }
    }

    private var cells: [CellLook] {
        let bad = grid.conflicts
        return (0..<81).map { c in
            CellLook(digit: grid[c], role: bad.contains(c) ? .wrong : .given,
                     fill: c == selected ? .selected : bad.contains(c) ? .error : .none)
        }
    }

    private func put(_ d: Int) {
        guard let c = selected else { return }
        grid[c] = d
        selected = min(80, c + 1)
        problem = nil
    }

    private func paste(_ text: String) {
        if let g = SudokuKit.Grid(text) { grid = g; problem = nil } else {
            problem = "That isn't a puzzle. Copy 81 characters, with 0 or a dot for each blank."
        }
    }

    private func play() {
        switch Generator.importPuzzle(grid) {
        case .success(let p):
            app.open(Game(puzzle: p, kind: .custom))
            dismiss()
        case .failure(.conflict): problem = "The same number appears twice in a row, column or box."
        case .failure(.noSolution): problem = "This puzzle can't be solved. Check for a typo."
        case .failure(.manySolutions): problem = "This puzzle has more than one answer. A number is probably missing."
        }
    }
}
