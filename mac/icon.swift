import AppKit
let out = CommandLine.arguments[1]
for (name, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()
    NSGradient(starting: NSColor(red: 0.09, green: 0.64, blue: 0.60, alpha: 1), ending: NSColor(red: 0.04, green: 0.31, blue: 0.42, alpha: 1))!
        .draw(in: NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185), angle: -90)
    // The same drawing as android/res/drawable/icon_front.xml, on its 108-unit grid with y downwards.
    let g = NSAffineTransform(); g.translateX(by: 512, yBy: 512); g.scaleX(by: 10.5, yBy: -10.5); g.translateX(by: -54, yBy: -54); g.concat()
    NSColor.white.set()
    NSBezierPath(roundedRect: NSRect(x: 26, y: 34, width: 34, height: 26), xRadius: 4, yRadius: 4).fill()
    NSBezierPath(roundedRect: NSRect(x: 66, y: 34, width: 16, height: 26), xRadius: 4, yRadius: 4).fill()
    let river = NSBezierPath()
    river.move(to: NSPoint(x: 28, y: 71))
    river.curve(to: NSPoint(x: 54, y: 71), controlPoint1: NSPoint(x: 36.7, y: 65), controlPoint2: NSPoint(x: 45.3, y: 65))
    river.curve(to: NSPoint(x: 80, y: 71), controlPoint1: NSPoint(x: 62.7, y: 77), controlPoint2: NSPoint(x: 71.3, y: 77))
    river.lineWidth = 4.5
    river.lineCapStyle = .round
    river.stroke()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}
