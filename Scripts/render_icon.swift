// Renders the Bodh app icon (gold line-art lotus on forest green) as a 1024×1024 PNG with no alpha.
// Usage: swift Scripts/render_icon.swift <output.png>
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
let size = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func rgb(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: 1)
}
let s = CGFloat(size)
// Background: forest with a soft radial lift in the centre.
ctx.setFillColor(rgb(0x233C33)); ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
let grad = CGGradient(colorsSpace: cs, colors: [rgb(0x30524A), rgb(0x233C33)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(grad, startCenter: CGPoint(x: s/2, y: s*0.55), startRadius: 0, endCenter: CGPoint(x: s/2, y: s*0.55), endRadius: s*0.62, options: [])

// Coordinates below use a top-left origin; flip.
ctx.translateBy(x: 0, y: s); ctx.scaleBy(x: 1, y: -1)
let gold = rgb(0xD9C38D)
ctx.setStrokeColor(gold); ctx.setLineWidth(s * 0.022); ctx.setLineCap(.round); ctx.setLineJoin(.round)
let c = CGPoint(x: s/2, y: s*0.57)
func petal(_ angle: CGFloat, _ length: CGFloat, _ width: CGFloat) {
    let tip = CGPoint(x: c.x + sin(angle)*length, y: c.y - cos(angle)*length)
    let mid = CGPoint(x: c.x + sin(angle)*length*0.5, y: c.y - cos(angle)*length*0.5)
    let nx = cos(angle)*width, ny = sin(angle)*width
    ctx.move(to: c)
    ctx.addQuadCurve(to: tip, control: CGPoint(x: mid.x - nx, y: mid.y - ny))
    ctx.addQuadCurve(to: c, control: CGPoint(x: mid.x + nx, y: mid.y + ny))
    ctx.strokePath()
}
let u = s * 0.62
for a: CGFloat in [-1.15, 1.15] { petal(a, u*0.36, u*0.11) }
for a: CGFloat in [-0.6, 0.6] { petal(a, u*0.44, u*0.13) }
petal(0, u*0.5, u*0.14)
ctx.move(to: CGPoint(x: c.x - u*0.36, y: c.y + u*0.08))
ctx.addQuadCurve(to: CGPoint(x: c.x + u*0.36, y: c.y + u*0.08), control: CGPoint(x: c.x, y: c.y + u*0.2))
ctx.strokePath()
// Three small ripples beneath.
ctx.setLineWidth(s * 0.012)
for (i, w) in [0.26, 0.18, 0.1].enumerated() {
    let y = c.y + u*0.2 + CGFloat(i) * s*0.035
    ctx.move(to: CGPoint(x: c.x - u*CGFloat(w), y: y)); ctx.addLine(to: CGPoint(x: c.x + u*CGFloat(w), y: y)); ctx.strokePath()
}
let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
