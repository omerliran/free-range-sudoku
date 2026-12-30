import Foundation

public struct RGB: Hashable, Sendable {
    public var r, g, b: Double
    public init(_ hex: Int) {
        r = Double(hex >> 16 & 255) / 255; g = Double(hex >> 8 & 255) / 255; b = Double(hex & 255) / 255
    }
    public func mixed(with o: RGB, _ t: Double) -> RGB {
        var out = self
        out.r += (o.r - r) * t; out.g += (o.g - g) * t; out.b += (o.b - b) * t
        return out
    }
    var luminance: Double {
        func f(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)
    }
    /// WCAG contrast ratio, 1...21.
    public func contrast(with o: RGB) -> Double {
        let a = luminance, b = o.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

public struct Palette: Hashable, Sendable {
    public var background, card, board, line, ink, soft, accent, onAccent, error, success, hint: RGB

    init(_ background: Int, _ card: Int, _ board: Int, _ line: Int, _ ink: Int, _ soft: Int,
         _ accent: Int, on onAccent: Int, error: Int, success: Int, hint: Int) {
        self.background = RGB(background); self.card = RGB(card); self.board = RGB(board); self.line = RGB(line)
        self.ink = RGB(ink); self.soft = RGB(soft); self.accent = RGB(accent); self.onAccent = RGB(onAccent)
        self.error = RGB(error); self.success = RGB(success); self.hint = RGB(hint)
    }

    // Cell fills are mixed from the seeds so every theme highlights the same way.
    public var peer: RGB { board.mixed(with: accent, 0.08) }
    public var same: RGB { board.mixed(with: accent, 0.20) }
    public var selected: RGB { board.mixed(with: accent, 0.34) }
    public var errorFill: RGB { board.mixed(with: error, 0.14) }
    public var hintFill: RGB { board.mixed(with: hint, 0.38) }
    public var hintUnit: RGB { board.mixed(with: hint, 0.13) }
}

public enum FontStyle: Sendable { case standard, rounded, serif, mono }

public enum ThemeID: String, CaseIterable, Codable, Sendable, Identifiable {
    case ink, ocean, forest, ember, sakura, newsprint, arcade, contrast

    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .ink: "Ink"
        case .ocean: "Ocean"
        case .forest: "Forest"
        case .ember: "Ember"
        case .sakura: "Sakura"
        case .newsprint: "Newsprint"
        case .arcade: "Arcade"
        case .contrast: "High Contrast"
        }
    }
    public var font: FontStyle {
        switch self {
        case .ink, .forest, .contrast: .standard
        case .ocean, .ember, .sakura: .rounded
        case .newsprint: .serif
        case .arcade: .mono
        }
    }

    public func palette(dark: Bool) -> Palette { dark ? darkPalette : lightPalette }

    private var lightPalette: Palette {
        switch self {
        case .ink: Palette(0xF1F4F9, 0xFFFFFF, 0xFFFFFF, 0xC3CAD6, 0x1B2333, 0x566074, 0x2B55DE, on: 0xFFFFFF, error: 0xC8262E, success: 0x1B7546, hint: 0xF2B632)
        case .ocean: Palette(0xE8F3F6, 0xFFFFFF, 0xFAFEFE, 0xB3CFD6, 0x0F2F3A, 0x44626C, 0x00687E, on: 0xFFFFFF, error: 0xC02A2A, success: 0x1B7546, hint: 0xF4B942)
        case .forest: Palette(0xEDF3EB, 0xFBFDFA, 0xFBFDFA, 0xBCCBB8, 0x1D2F22, 0x506252, 0x28693C, on: 0xFFFFFF, error: 0xB92B27, success: 0x28693C, hint: 0xEDB83D)
        case .ember: Palette(0xFBEFE8, 0xFFFFFF, 0xFFFCFA, 0xE5C8B8, 0x3B2015, 0x775546, 0xA8440C, on: 0xFFFFFF, error: 0xB0122B, success: 0x2B7040, hint: 0xF0B429)
        case .sakura: Palette(0xFBF0F5, 0xFFFFFF, 0xFFFBFD, 0xE3C4D2, 0x43202F, 0x7A5365, 0xA3297A, on: 0xFFFFFF, error: 0xC2211C, success: 0x2B7040, hint: 0xF2BC45)
        case .newsprint: Palette(0xEBEBE8, 0xF8F8F6, 0xF8F8F6, 0xBDBDB9, 0x1A1A1A, 0x585856, 0x3A4F6B, on: 0xFFFFFF, error: 0xB81F1F, success: 0x2E6B42, hint: 0xE3BC55)
        case .arcade: Palette(0xF0ECFA, 0xFFFFFF, 0xFDFCFF, 0xCBBFE8, 0x25124A, 0x625187, 0x771DCD, on: 0xFFFFFF, error: 0xC41E3F, success: 0x147A5C, hint: 0xF5C030)
        case .contrast: Palette(0xFFFFFF, 0xF2F2F2, 0xFFFFFF, 0x767676, 0x000000, 0x333333, 0x0033CC, on: 0xFFFFFF, error: 0xB00000, success: 0x005C2E, hint: 0xFFC400)
        }
    }

    private var darkPalette: Palette {
        switch self {
        case .ink: Palette(0x0F131C, 0x1A2030, 0x161C29, 0x38435A, 0xE8ECF5, 0x9AA6BE, 0x8AA7FF, on: 0x0F131C, error: 0xFF8585, success: 0x5FD39A, hint: 0xE9B949)
        case .ocean: Palette(0x08171D, 0x11262F, 0x0D2028, 0x2B4B57, 0xDDF1F5, 0x8FB3BD, 0x52CFE3, on: 0x08171D, error: 0xFF8C85, success: 0x6BD9A4, hint: 0xEDBE57)
        case .forest: Palette(0x0E1611, 0x18241B, 0x142018, 0x34493A, 0xE3EFE4, 0x9BB39F, 0x7FD194, on: 0x0E1611, error: 0xFF8F86, success: 0x7FD194, hint: 0xE5BB52)
        case .ember: Palette(0x1B110C, 0x2A1B14, 0x231610, 0x57392B, 0xF9E8DF, 0xC7A392, 0xFFA06B, on: 0x1B110C, error: 0xFF8296, success: 0x7FCF98, hint: 0xEFC24F)
        case .sakura: Palette(0x1C1118, 0x2A1A24, 0x24161F, 0x553847, 0xF8E6ED, 0xC29DAD, 0xFF9CCB, on: 0x1C1118, error: 0xFF8A75, success: 0x82D3A0, hint: 0xEEC35A)
        case .newsprint: Palette(0x141414, 0x1F1F1F, 0x1B1B1B, 0x454545, 0xEDEDED, 0xA6A6A6, 0xA9C0DC, on: 0x141414, error: 0xFF8C8C, success: 0x8CCBA0, hint: 0xD9B75E)
        case .arcade: Palette(0x0E0820, 0x1A1136, 0x150D2C, 0x3F2F70, 0xF0EAFF, 0xAC9FD6, 0x3DF0C8, on: 0x0E0820, error: 0xFF7D9C, success: 0x3DF0C8, hint: 0xFFD23F)
        case .contrast: Palette(0x000000, 0x141414, 0x000000, 0x8A8A8A, 0xFFFFFF, 0xD6D6D6, 0xFFD60A, on: 0x000000, error: 0xFF9090, success: 0x7CFFB2, hint: 0x5AC8FF)
        }
    }
}
