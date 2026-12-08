// Render SF Symbols to transparent 128px PNGs for the Alfred "Menus" workflows.
// Usage: swift render_symbols.swift <symbol> <hex rgb> <out.png> [<symbol> <hex> <out> ...]
import AppKit

func color(_ hex: String) -> NSColor {
    let v = UInt32(hex, radix: 16)!
    return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

let size: CGFloat = 128
let args = Array(CommandLine.arguments.dropFirst())
var failed = false
for i in stride(from: 0, to: args.count, by: 3) {
    let (name, hex, out) = (args[i], args[i + 1], args[i + 2])
    let config = NSImage.SymbolConfiguration(pointSize: 72, weight: .regular)
        .applying(NSImage.SymbolConfiguration(paletteColors: [color(hex)]))
    guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(config) else {
        FileHandle.standardError.write("missing symbol: \(name)\n".data(using: .utf8)!)
        failed = true
        continue
    }
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = symbol.size
    let scale = min((size * 0.8) / s.width, (size * 0.8) / s.height)
    let w = s.width * scale, h = s.height * scale
    symbol.draw(in: NSRect(x: (size - w) / 2, y: (size - h) / 2, width: w, height: h))
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
}
exit(failed ? 1 : 0)
