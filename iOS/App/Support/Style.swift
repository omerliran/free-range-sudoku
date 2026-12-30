import SudokuKit
import SwiftUI

extension Color {
    init(_ c: RGB) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b) }
    init(hex: Int) { self.init(RGB(hex)) }
}

extension FontStyle {
    var design: Font.Design {
        switch self {
        case .standard: .default
        case .rounded: .rounded
        case .serif: .serif
        case .mono: .monospaced
        }
    }
}

/// The current theme's colors, ready for SwiftUI.
struct Look: Equatable {
    var palette: Palette
    var font: Font.Design

    init(_ theme: ThemeID, dark: Bool) { palette = theme.palette(dark: dark); font = theme.font.design }

    var background: Color { Color(palette.background) }
    var card: Color { Color(palette.card) }
    var board: Color { Color(palette.board) }
    var line: Color { Color(palette.line) }
    var ink: Color { Color(palette.ink) }
    var soft: Color { Color(palette.soft) }
    var accent: Color { Color(palette.accent) }
    var onAccent: Color { Color(palette.onAccent) }
    var error: Color { Color(palette.error) }
    var success: Color { Color(palette.success) }
    var hint: Color { Color(palette.hint) }

    func digit(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: font) }
}

extension EnvironmentValues {
    @Entry var look = Look(.ink, dark: false)
}

extension View {
    /// Applies the active profile's theme. Use once on the root and once on every sheet or cover.
    func themed() -> some View { modifier(Themed()) }

    func cardStyle(padding: CGFloat = 16) -> some View { modifier(CardStyle(padding: padding)) }

    /// Keeps text lines readable on iPad.
    func readableWidth(_ width: CGFloat = 680) -> some View {
        frame(maxWidth: width).frame(maxWidth: .infinity)
    }
}

private struct Themed: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let look = Look(model.settings.theme, dark: scheme == .dark)
        content
            .environment(\.look, look)
            .fontDesign(look.font)
            .foregroundStyle(look.ink)
            .tint(look.accent)
            .background(look.background.ignoresSafeArea())
            .onChange(of: model.settings.appearance, initial: true) { _, new in
                let style: UIUserInterfaceStyle = switch new { case .system: .unspecified; case .light: .light; case .dark: .dark }
                for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                    scene.windows.forEach { $0.overrideUserInterfaceStyle = style }
                }
            }
    }
}

private struct CardStyle: ViewModifier {
    @Environment(\.look) private var look
    var padding: CGFloat
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(look.card, in: .rect(cornerRadius: 14))
    }
}

struct PrimaryButton: ButtonStyle {
    @Environment(\.look) private var look
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(look.onAccent)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(look.accent, in: .rect(cornerRadius: 12))
            .opacity(enabled ? configuration.isPressed ? 0.8 : 1 : 0.4)
    }
}

struct SecondaryButton: ButtonStyle {
    @Environment(\.look) private var look
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(look.accent)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(look.accent.opacity(0.12), in: .rect(cornerRadius: 12))
            .opacity(enabled ? configuration.isPressed ? 0.7 : 1 : 0.4)
    }
}

/// A button that is only words. The accent color is what says it can be tapped.
struct TextButton: ButtonStyle {
    @Environment(\.look) private var look
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(look.accent)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A row or card that dims while pressed.
struct PressableButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(.rect).opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Difficulty drawn as a sudoku box: the harder the level, the fewer clues are filled in.
struct LevelGlyph: View {
    @Environment(\.look) private var look
    var difficulty: Difficulty
    var size: CGFloat = 36

    private static let order = [4, 0, 8, 2, 6, 1, 7, 3, 5]

    var body: some View {
        let filled = Set(Self.order.prefix(8 - difficulty.level))
        let gap = size * 0.07, cell = (size - gap * 2) / 3
        Canvas { ctx, _ in
            for i in 0..<9 {
                let r = CGRect(x: CGFloat(i % 3) * (cell + gap), y: CGFloat(i / 3) * (cell + gap), width: cell, height: cell)
                let p = Path(roundedRect: r, cornerRadius: cell * 0.22)
                ctx.fill(p, with: .color(filled.contains(i) ? look.accent : look.accent.opacity(0.16)))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct AvatarView: View {
    var avatar: Avatar
    var size: CGFloat = 40
    var body: some View {
        Image(systemName: avatar.symbol)
            .font(.system(size: size * 0.46))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: Avatar.colors[abs(avatar.color) % Avatar.colors.count]), in: .circle)
            .accessibilityHidden(true)
    }
}

struct Meter: View {
    @Environment(\.look) private var look
    var value: Double
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { g in
            Capsule().fill(look.accent.opacity(0.16))
                .overlay(alignment: .leading) {
                    Capsule().fill(look.accent).frame(width: value <= 0 ? 0 : max(height, g.size.width * min(1, value)))
                }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

func clock(_ seconds: Double) -> String {
    let s = Int(seconds)
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}

extension DayKey {
    static var today: DayKey { DayKey(.now) }

    func formatted(_ template: String) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = .gmt
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: Date(timeIntervalSince1970: Double(ordinal) * 86_400))
    }
}

enum AppInfo {
    // Opened in the browser when tapped. The app itself never goes online.
    static let source = URL(string: "https://github.com/omerliran/free-range-sudoku")!
    static let privacy = URL(string: "https://github.com/omerliran/free-range-sudoku/blob/main/PRIVACY.md")!
    static let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Sudoku"
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
}
