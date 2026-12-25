import AppKit

let d = ".build/HUAN.iconset/"
for s in [16, 32, 128, 256, 512] {
  for m in [1, 2] {
    let n = s * m
    let b = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: b)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x: CGFloat(n) / 1024, y: CGFloat(n) / 1024)
    let bg = NSBezierPath(
      roundedRect: CGRect(x: 96, y: 96, width: 832, height: 832), xRadius: 190, yRadius: 190)
    NSGradient(colors: [
      NSColor(srgbRed: 0.47, green: 0.32, blue: 0.79, alpha: 1),
      NSColor(srgbRed: 0.16, green: 0.09, blue: 0.33, alpha: 1),
    ])!.draw(in: bg, angle: -75)
    let ivory = NSColor(srgbRed: 1, green: 0.96, blue: 0.88, alpha: 1).cgColor
    func point(_ x: Int, _ y: Int) -> CGPoint { CGPoint(x: x, y: y) }
    func move(_ x: Int, _ y: Int) { c.move(to: point(x, y)) }
    func curve(_ a: Int, _ b: Int, _ d: Int, _ e: Int, _ x: Int, _ y: Int) {
      c.addCurve(to: point(x, y), control1: point(a, b), control2: point(d, e))
    }
    c.setFillColor(ivory)
    move(280, 756)
    curve(278, 805, 320, 767, 400, 704)
    curve(460, 720, 564, 720, 624, 704)
    curve(704, 767, 746, 805, 744, 756)
    curve(741, 620, 774, 504, 512, 415)
    curve(250, 504, 283, 620, 280, 756)
    c.fillPath()
    c.setFillColor(NSColor(srgbRed: 0.19, green: 0.1, blue: 0.36, alpha: 1).cgColor)
    move(350, 584)
    curve(440, 703, 584, 703, 674, 584)
    curve(584, 466, 440, 466, 350, 584)
    c.fillPath()
    c.setFillColor(NSColor(srgbRed: 1, green: 0.72, blue: 0.23, alpha: 1).cgColor)
    c.fillEllipse(in: CGRect(x: 448, y: 520, width: 128, height: 128))
    c.setFillColor(NSColor(srgbRed: 0.18, green: 0.09, blue: 0.32, alpha: 1).cgColor)
    move(512, 636)
    curve(483, 604, 483, 564, 512, 532)
    curve(541, 564, 541, 604, 512, 636)
    c.fillPath()
    for i in 0...1 {
      c.saveGState()
      if i == 1 {
        c.translateBy(x: 1024, y: 0)
        c.scaleBy(x: -1, y: 1)
      }
      c.setFillColor(ivory)
      move(458, 264)
      curve(370, 322, 170, 380, 235, 577)
      curve(265, 433, 454, 460, 458, 264)
      c.fillPath()
      c.restoreGState()
    }
    c.setFillColor(NSColor(srgbRed: 1, green: 0.72, blue: 0.23, alpha: 1).cgColor)
    move(512, 379)
    curve(461, 326, 485, 245, 512, 204)
    curve(539, 245, 563, 326, 512, 379)
    c.fillPath()
    try! b.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: d + "icon_\(s)x\(s)" + (m == 2 ? "@2x" : "") + ".png"))
  }
}
