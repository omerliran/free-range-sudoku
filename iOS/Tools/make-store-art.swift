// Draws the App Store header and search results images: swift Tools/make-store-art.swift ../Store/artwork
// The same mark as the app icon, one cell left to fill, with the number that belongs there out for a walk.
// Add "guides" as a second argument to outline Apple's safe areas.
import AppKit

let blue = 0x2B55DE, ink = 0x1B2333, amber = 0xF2B632, white = 0xFFFFFF
let guides = CommandLine.arguments.dropFirst(2).contains("guides")

func color(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}

/// A canvas measured from the top left, like Apple's safe areas.
struct Canvas {
    let ctx: CGContext, size: CGSize
    init(_ w: Int, _ h: Int) {
        size = CGSize(width: w, height: h)
        ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(color(blue)); ctx.fill(CGRect(origin: .zero, size: size))
    }
    func fill(_ r: CGRect, _ radius: CGFloat, _ c: CGColor) {
        ctx.setFillColor(c); ctx.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)); ctx.fillPath()
    }
    func stroke(_ r: CGRect, _ radius: CGFloat, _ width: CGFloat, _ c: CGColor) {
        ctx.setStrokeColor(c); ctx.setLineWidth(width)
        let inner = max(radius - width / 2, 0)
        ctx.addPath(CGPath(roundedRect: r.insetBy(dx: width / 2, dy: width / 2), cornerWidth: inner, cornerHeight: inner, transform: nil)); ctx.strokePath()
    }
    func digit(_ n: Int, _ r: CGRect, _ points: CGFloat, _ weight: NSFont.Weight, _ c: CGColor) {
        let font = NSFont.systemFont(ofSize: points, weight: weight)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: "\(n)", attributes: [.font: font, .foregroundColor: NSColor(cgColor: c)!]))
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        ctx.saveGState()
        ctx.translateBy(x: r.midX - width / 2, y: r.midY + font.capHeight / 2); ctx.scaleBy(x: 1, y: -1)
        ctx.textMatrix = .identity; ctx.textPosition = .zero; CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
    /// The number that got out: the only tilted, raised thing in the picture.
    func loose(_ n: Int, center: CGPoint, side: CGFloat, degrees: CGFloat) {
        let r = CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y); ctx.rotate(by: degrees * .pi / 180)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -side * 0.08), blur: side * 0.2, color: color(0x0B1B52, 0.45))
        fill(r, side * 0.22, color(amber))
        ctx.restoreGState()
        digit(n, r, side * 0.66, .bold, color(ink))
        ctx.restoreGState()
    }
    func save(_ name: String, safe: CGRect) {
        if guides { stroke(safe, 0, 8, color(0xFF2D95)) }
        let folder = URL(filePath: CommandLine.arguments[1])
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: folder.appending(path: name))
    }
}

let solution = ["534678912", "672195348", "198342567", "859761423", "426853791", "713924856", "961537284", "287419635", "345286179"]
    .map { $0.map { $0.wholeNumberValue! } }
func sees(_ a: (Int, Int), _ b: (Int, Int)) -> Bool { a.0 == b.0 || a.1 == b.1 || (a.0 / 3 == b.0 / 3 && a.1 / 3 == b.1 / 3) }

/// Close up on the middle of a board. The cells that prove the missing number are lit.
func header() {
    let c = Canvas(3840, 1646), tile: CGFloat = 392, gap: CGFloat = 24, box: CGFloat = 66, open = (4, 4)
    func offset(_ i: Int) -> CGFloat { CGFloat(i - 4) * (tile + gap) + CGFloat(i / 3 - 1) * (box - gap) }
    for row in 0..<9 { for col in 0..<9 {
        let r = CGRect(x: 1920 + offset(col) - tile / 2, y: 752 + offset(row) - tile / 2, width: tile, height: tile)
        if (row, col) == open { c.stroke(r, tile * 0.22, tile * 0.1, color(amber)); continue }
        let lit = sees((row, col), open)
        c.fill(r, tile * 0.22, lit ? color(white) : color(white, 0.13))
        c.digit(solution[row][col], r, tile * 0.56, .semibold, lit ? color(blue) : color(white, 0.3))
    } }
    // Placed so it overlaps its neighbors' corners but none of their digits.
    c.loose(solution[open.0][open.1], center: CGPoint(x: 2108, y: 950), side: 320, degrees: 11)
    c.save("header.png", safe: CGRect(x: 1097, y: 493, width: 1646, height: 661))
}

/// The whole board as it looks in the game, with one number stepping off the edge.
func search() {
    let c = Canvas(3840, 2560), cell: CGFloat = 250, side = cell * 9, open = (4, 8)
    let board = CGRect(x: 490, y: (2560 - side) / 2, width: side, height: side)
    // Swapping 1 and 5 keeps the board valid and puts a 5 at the end of the middle row.
    let grid = solution.map { $0.map { $0 == 1 ? 5 : $0 == 5 ? 1 : $0 } }
    let given = ["110010011", "100110010", "011001100", "100101001", "010010100", "101101001", "001100110", "010011001", "110010011"].map(Array.init)
    c.ctx.saveGState()
    c.ctx.setShadow(offset: CGSize(width: 0, height: -30), blur: 110, color: color(0x0B1B52, 0.4))
    c.fill(board.insetBy(dx: -12, dy: -12), 60, color(ink))
    c.ctx.restoreGState()
    c.ctx.saveGState()
    c.ctx.addPath(CGPath(roundedRect: board, cornerWidth: 48, cornerHeight: 48, transform: nil)); c.ctx.clip()
    c.ctx.setFillColor(color(white)); c.ctx.fill(board)
    for row in 0..<9 { for col in 0..<9 {
        let r = CGRect(x: board.minX + CGFloat(col) * cell, y: board.minY + CGFloat(row) * cell, width: cell, height: cell)
        if (row, col) == open { c.ctx.setFillColor(color(0xFBE4B1)); c.ctx.fill(r); continue }
        if sees((row, col), open) { c.ctx.setFillColor(color(0xE3E9FC)); c.ctx.fill(r) }
        let printed = given[row][col] == "1"
        c.digit(grid[row][col], r, cell * 0.62, printed ? .semibold : .regular, color(printed ? ink : blue))
    } }
    for i in [1, 2, 4, 5, 7, 8, 3, 6] { // thick lines last, so thin ones don't cut them
        let bold = i % 3 == 0, w: CGFloat = bold ? 14 : 5, at = CGFloat(i) * cell
        c.ctx.setFillColor(color(bold ? ink : 0xC3CAD6))
        c.ctx.fill([CGRect(x: board.minX + at - w / 2, y: board.minY, width: w, height: side), CGRect(x: board.minX, y: board.minY + at - w / 2, width: side, height: w)])
    }
    c.ctx.restoreGState()
    c.loose(grid[open.0][open.1], center: CGPoint(x: 2805, y: 1290), side: 320, degrees: 12)
    c.save("search.png", safe: CGRect(x: 836, y: 765, width: 2168, height: 1030))
}

header()
search()
