import SudokuKit
import SwiftUI

/// How one cell should be drawn.
struct CellLook: Equatable {
    enum Role: Equatable { case given, entry, wrong, right, hinted }
    enum Fill: Equatable { case none, peer, same, selected, error, right, hintUnit, hint, hintAlt }

    var digit = 0
    var notes = DigitSet()
    var role = Role.given
    var fill = Fill.none
    /// Notes the hint removes, and notes the pattern is built from.
    var struck = DigitSet()
    var marked = DigitSet()
    var outlined = false
}

/// Cells that hop in sequence when a row, column, box or the whole board is finished.
struct Pulse: Equatable {
    var id = 0
    var delays: [Int: Double] = [:]
}

/// Draws any 9×9 board: games, lessons, the tutorial and the puzzle editor.
struct BoardView: View {
    @Environment(\.look) private var look
    var cells: [CellLook]
    var pulse = Pulse()
    var label: (Int) -> String
    var tap: ((Int) -> Void)?

    var body: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height), cell = side / 9
            VStack(spacing: 0) {
                ForEach(0..<9, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<9, id: \.self) { c in
                            let i = r * 9 + c
                            CellView(cell: cells[i], size: cell, pulse: pulse.delays[i].map { Pulse(id: pulse.id, delays: [i: $0]) })
                                .accessibilityElement()
                                .accessibilityLabel(label(i))
                                .accessibilityAddTraits(tap == nil ? [] : .isButton)
                                .accessibilityAddTraits(cells[i].fill == .selected ? .isSelected : [])
                                .accessibilityAction { tap?(i) }
                        }
                    }
                }
            }
            .background(look.board)
            .overlay { GridLines().allowsHitTesting(false) }
            .clipShape(.rect(cornerRadius: 6))
            .contentShape(.rect)
            .gesture(SpatialTapGesture().onEnded { e in
                let c = Int(e.location.x / cell), r = Int(e.location.y / cell)
                if (0..<9).contains(c), (0..<9).contains(r) { tap?(r * 9 + c) }
            }, isEnabled: tap != nil)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct GridLines: View {
    @Environment(\.look) private var look
    var body: some View {
        Canvas { ctx, size in
            func lines(_ indices: [Int], _ width: CGFloat, _ color: Color) {
                var p = Path()
                for i in indices {
                    let x = size.width * CGFloat(i) / 9
                    p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                    p.move(to: CGPoint(x: 0, y: x)); p.addLine(to: CGPoint(x: size.width, y: x))
                }
                ctx.stroke(p, with: .color(color), lineWidth: width)
            }
            lines([1, 2, 4, 5, 7, 8], 0.75, look.line)
            lines([3, 6], 2, look.ink)
            ctx.stroke(Path(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), cornerRadius: 5), with: .color(look.ink), lineWidth: 2)
        }
        .accessibilityHidden(true)
    }
}

private struct CellView: View {
    @Environment(\.look) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var cell: CellLook
    var size: CGFloat
    var pulse: Pulse?

    var body: some View {
        ZStack {
            fill
            if cell.outlined { Rectangle().strokeBorder(look.accent, lineWidth: 2.5) }
            if cell.digit != 0 { digit } else if !cell.notes.isEmpty { notes }
        }
        .frame(width: size, height: size)
    }

    private var fill: Color {
        let p = look.palette
        return switch cell.fill {
        case .none: .clear
        case .peer: Color(p.peer)
        case .same: Color(p.same)
        case .selected: Color(p.selected)
        case .error: Color(p.errorFill)
        case .right: look.success.opacity(0.18)
        case .hintUnit: Color(p.hintUnit)
        case .hint: Color(p.hintFill)
        case .hintAlt: Color(p.selected)
        }
    }

    private var digit: some View {
        let color: Color = switch cell.role {
        case .given: look.ink
        case .entry: look.accent
        case .wrong: look.error
        case .right: look.success
        case .hinted: look.ink
        }
        return Text(verbatim: "\(cell.digit)")
            .font(look.digit(size * 0.6, cell.role == .given ? .medium : .regular))
            .foregroundStyle(color)
            .overlay {
                // A slash as well as red, so it reads without color.
                if cell.role == .wrong {
                    Capsule().fill(look.error).frame(width: size * 0.62, height: 2).rotationEffect(.degrees(-45))
                }
            }
            .keyframeAnimator(initialValue: 1.0, trigger: pulse?.id ?? 0) { view, scale in
                view.scaleEffect(scale)
            } keyframes: { _ in
                LinearKeyframe(1, duration: max(0.01, pulse?.delays.values.first ?? 0.01))
                SpringKeyframe(pulse == nil || reduceMotion ? 1 : 1.35, duration: 0.14)
                SpringKeyframe(1, duration: 0.3)
            }
    }

    private var notes: some View {
        let third = (size - 4) / 3
        return VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(1...3, id: \.self) { c in
                        let d = r * 3 + c
                        note(d).frame(width: third, height: third)
                    }
                }
            }
        }
    }

    @ViewBuilder private func note(_ d: Int) -> some View {
        if cell.notes.has(d) {
            let struck = cell.struck.has(d), marked = cell.marked.has(d)
            Text(verbatim: "\(d)")
                .font(look.digit(size * 0.25, struck || marked ? .bold : .medium))
                .foregroundStyle(struck ? look.error : marked ? look.ink : look.soft)
                .overlay { if struck { Rectangle().fill(look.error).frame(height: 1.5) } }
        } else {
            Color.clear
        }
    }
}

/// A picture of a puzzle for cards. Not interactive.
struct MiniBoard: View {
    @Environment(\.look) private var look
    var filled: [Bool]
    var size: CGFloat

    var body: some View {
        Canvas { ctx, s in
            let cell = s.width / 9
            for i in 0..<81 where filled[i] {
                let r = CGRect(x: CGFloat(i % 9) * cell, y: CGFloat(i / 9) * cell, width: cell, height: cell).insetBy(dx: cell * 0.16, dy: cell * 0.16)
                ctx.fill(Path(roundedRect: r, cornerRadius: cell * 0.16), with: .color(look.accent))
            }
            var p = Path()
            for i in [3, 6] {
                let x = cell * CGFloat(i)
                p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: s.height))
                p.move(to: CGPoint(x: 0, y: x)); p.addLine(to: CGPoint(x: s.width, y: x))
            }
            ctx.stroke(p, with: .color(look.line), lineWidth: 1)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
