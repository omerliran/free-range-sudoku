// Draws the app icon: swift Tools/make-icon.swift App/Assets.xcassets/AppIcon.appiconset
// A sudoku box with one cell left to fill, the same mark as the Starter level.
import AppKit

func color(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}
func icon(_ name: String, background: Int?, tile: Int, open: Int) {
    let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: (background == nil ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
    if let background { ctx.setFillColor(color(background)); ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024)) }
    let cell: CGFloat = 188, gap: CGFloat = 26, start = (1024 - cell * 3 - gap * 2) / 2
    for i in 0..<9 {
        let r = CGRect(x: start + CGFloat(i % 3) * (cell + gap), y: start + CGFloat(i / 3) * (cell + gap), width: cell, height: cell)
        if i == 5 {
            ctx.setStrokeColor(color(open)); ctx.setLineWidth(20)
            ctx.addPath(CGPath(roundedRect: r.insetBy(dx: 10, dy: 10), cornerWidth: 34, cornerHeight: 34, transform: nil)); ctx.strokePath()
        } else {
            ctx.setFillColor(color(tile))
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: 42, cornerHeight: 42, transform: nil)); ctx.fillPath()
        }
    }
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]).appending(path: name))
}
icon("light.png", background: 0x2B55DE, tile: 0xFFFFFF, open: 0xF2B632)
icon("dark.png", background: nil, tile: 0x8AA7FF, open: 0xE9B949)
icon("tinted.png", background: 0x000000, tile: 0xB8B8B8, open: 0xFFFFFF)
