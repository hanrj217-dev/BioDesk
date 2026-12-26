import AppKit

let icon = NSImage(size: NSSize(width: 1024, height: 1024))
icon.lockFocus()
let base = NSBezierPath(roundedRect: NSRect(x: 20, y: 20, width: 984, height: 984), xRadius: 218, yRadius: 218)
NSGradient(starting: NSColor(red: 0.13, green: 0.31, blue: 0.25, alpha: 1), ending: NSColor(red: 0.25, green: 0.52, blue: 0.38, alpha: 1))!.draw(in: base, angle: 70)
let page = NSBezierPath(roundedRect: NSRect(x: 242, y: 202, width: 540, height: 626), xRadius: 40, yRadius: 40)
NSColor(red: 0.97, green: 0.96, blue: 0.91, alpha: 1).setFill(); page.fill()
let leaf = NSBezierPath()
leaf.move(to: NSPoint(x: 398, y: 484))
leaf.curve(to: NSPoint(x: 658, y: 704), controlPoint1: NSPoint(x: 323, y: 677), controlPoint2: NSPoint(x: 537, y: 701))
leaf.curve(to: NSPoint(x: 398, y: 484), controlPoint1: NSPoint(x: 674, y: 559), controlPoint2: NSPoint(x: 564, y: 458))
NSColor(red: 0.22, green: 0.46, blue: 0.34, alpha: 1).setFill(); leaf.fill()
let stem = NSBezierPath(); stem.move(to: NSPoint(x: 392, y: 452)); stem.curve(to: NSPoint(x: 603, y: 654), controlPoint1: NSPoint(x: 413, y: 530), controlPoint2: NSPoint(x: 530, y: 584)); stem.lineWidth = 12; stem.lineCapStyle = .round; NSColor(red: 0.14, green: 0.34, blue: 0.25, alpha: 1).setStroke(); stem.stroke()
for (y, width) in [(365.0, 330.0), (313.0, 230.0)] {
    let line = NSBezierPath(roundedRect: NSRect(x: 347, y: y, width: width, height: 15), xRadius: 7, yRadius: 7)
    NSColor(red: 0.66, green: 0.68, blue: 0.58, alpha: 1).setFill(); line.fill()
}
icon.unlockFocus()
let bitmap = NSBitmapImageRep(data: icon.tiffRepresentation!)!
let png = bitmap.representation(using: .png, properties: [:])!
func big(_ n: Int) -> Data { var value = UInt32(n).bigEndian; return withUnsafeBytes(of: &value) { Data($0) } }
var data = Data("icns".utf8); data.append(big(png.count + 16)); data.append(Data("ic10".utf8)); data.append(big(png.count + 8)); data.append(png)
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
