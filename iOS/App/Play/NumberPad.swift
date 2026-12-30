import SudokuKit
import SwiftUI

struct NumberPad: View {
    @Environment(\.look) private var look
    var columns: Int
    var keyHeight: CGFloat
    var notes = false
    var locked: Int?
    var remaining: ((Int) -> Int)?
    var press: (Int) -> Void
    var hold: ((Int) -> Void)?

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
            ForEach(1...9, id: \.self) { d in key(d) }
        }
    }

    private func key(_ d: Int) -> some View {
        let left = remaining?(d), done = (left ?? 1) <= 0, on = locked == d
        return Button { press(d) } label: {
            Text(verbatim: "\(d)")
                .font(look.digit(min(30, keyHeight * (notes ? 0.42 : 0.56)), .medium))
                .foregroundStyle(on ? look.onAccent : done ? look.soft.opacity(0.5) : notes ? look.soft : look.accent)
                .frame(maxWidth: .infinity, minHeight: keyHeight)
                .overlay(alignment: columns == 9 ? .bottom : .bottomTrailing) {
                    if let left, !done {
                        Text(verbatim: "\(left)").font(.system(size: 10, weight: .medium)).monospacedDigit()
                            .foregroundStyle(on ? look.onAccent : look.soft)
                            .padding(columns == 9 ? 3 : 7)
                    }
                }
                .background(on ? look.accent : look.card, in: .rect(cornerRadius: 10))
                .overlay {
                    if notes { RoundedRectangle(cornerRadius: 10).strokeBorder(look.accent, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])) }
                }
        }
        .buttonStyle(PressableButton())
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.4).onEnded { _ in hold?(d) }, isEnabled: hold != nil)
        .accessibilityLabel("\(notes ? "Note " : "")\(d)")
        .accessibilityValue(left.map { $0 > 0 ? "\($0) left" : "all placed" } ?? "")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
