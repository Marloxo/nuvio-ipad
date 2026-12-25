// Draws the shortcut's own icon (a refresh ring around a tablet) as a 1024px PNG.
import AppKit

let out = CommandLine.arguments[1]
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(red: 0.04, green: 0.22, blue: 0.27, alpha: 1),
           ending: NSColor(red: 0.07, green: 0.52, blue: 0.53, alpha: 1))!.draw(in: tile, angle: 90)

let centre = NSPoint(x: 512, y: 512)
NSColor.white.set()
let ring = NSBezierPath()
ring.appendArc(withCenter: centre, radius: 270, startAngle: 60, endAngle: 0, clockwise: false)
ring.lineWidth = 58
ring.lineCapStyle = .round
ring.stroke()

// arrow head at the 0 degree end, pointing along the ring
let head = NSBezierPath()
head.move(to: NSPoint(x: 712, y: 500))
head.line(to: NSPoint(x: 852, y: 500))
head.line(to: NSPoint(x: 782, y: 610))
head.close()
head.fill()

NSBezierPath(roundedRect: NSRect(x: 402, y: 372, width: 220, height: 280), xRadius: 30, yRadius: 30).fill()
NSColor(red: 0.05, green: 0.34, blue: 0.38, alpha: 1).set()
NSBezierPath(roundedRect: NSRect(x: 424, y: 408, width: 176, height: 220), xRadius: 10, yRadius: 10).fill()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
