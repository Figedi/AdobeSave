import AppKit

// Render at 2× so Finder's background stays crisp on Retina displays.
let destination = CommandLine.arguments[1]
let iconPath = CommandLine.arguments[2]
let width = 720
let height = 460
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width * 2,
    pixelsHigh: height * 2, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
    isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
bitmap.size = NSSize(width: width, height: height)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let canvas = NSRect(x: 0, y: 0, width: width, height: height)
NSGradient(starting: NSColor(calibratedRed: 0.97, green: 0.96, blue: 1, alpha: 1),
           ending: NSColor(calibratedRed: 0.90, green: 0.94, blue: 1, alpha: 1))!
    .draw(in: canvas, angle: -70)

func label(_ text: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    (text as NSString).draw(in: NSRect(x: 30, y: y, width: 660, height: size * 2),
        withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                         .foregroundColor: color, .paragraphStyle: style])
}
if let icon = NSImage(contentsOfFile: iconPath) {
    icon.draw(in: NSRect(x: 328, y: 339, width: 64, height: 64))
}
label("A little nudge. A safer save.", y: 290, size: 27, weight: .semibold,
      color: NSColor(calibratedRed: 0.16, green: 0.20, blue: 0.34, alpha: 1))
label("Drag AdobeSave into Applications to install", y: 259, size: 15, weight: .regular,
      color: NSColor(calibratedRed: 0.38, green: 0.42, blue: 0.53, alpha: 1))

let arrow = NSBezierPath()
arrow.move(to: NSPoint(x: 320, y: 194))
arrow.line(to: NSPoint(x: 400, y: 194))
arrow.move(to: NSPoint(x: 386, y: 208))
arrow.line(to: NSPoint(x: 400, y: 194))
arrow.line(to: NSPoint(x: 386, y: 180))
arrow.lineWidth = 3
arrow.lineCapStyle = .round
arrow.lineJoinStyle = .round
NSColor(calibratedRed: 0.48, green: 0.52, blue: 0.70, alpha: 1).setStroke()
arrow.stroke()
label("Once installed, open AdobeSave from Applications.", y: 45, size: 13,
      weight: .regular, color: NSColor(calibratedRed: 0.43, green: 0.47, blue: 0.57, alpha: 1))
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: destination))
