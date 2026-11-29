// Renders the Vardo TV icon as an opaque 1024×1024 PNG: a glowing gradient "V" on near-black.
// Usage: swift tool/make_icon.swift <output.png>
import CoreGraphics
import Foundation
import ImageIO

let s: CGFloat = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(
  data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat(h >> 16 & 0xFF) / 255, green: CGFloat(h >> 8 & 0xFF) / 255,
    blue: CGFloat(h & 0xFF) / 255, alpha: a)
}
func gradient(_ c: [CGColor]) -> CGGradient { CGGradient(colorsSpace: space, colors: c as CFArray, locations: nil)! }

// Background and a warm glow behind the mark.
ctx.drawLinearGradient(gradient([rgb(0x07070B), rgb(0x1A1424)]), start: .zero, end: CGPoint(x: 0, y: s), options: [])
let c = CGPoint(x: s / 2, y: s / 2 - 20)
ctx.drawRadialGradient(
  gradient([rgb(0xFF5A3C, 0.45), rgb(0xFF2D75, 0)]),
  startCenter: c, startRadius: 0, endCenter: c, endRadius: 470, options: [])

// The "V": two thick rounded strokes, filled with the brand gradient.
ctx.setLineWidth(150)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.move(to: CGPoint(x: 292, y: 742))
ctx.addLine(to: CGPoint(x: 512, y: 296))
ctx.addLine(to: CGPoint(x: 732, y: 742))
ctx.replacePathWithStrokedPath()
ctx.clip()
ctx.drawLinearGradient(
  gradient([rgb(0xFFB443), rgb(0xFF5A3C), rgb(0xFF2D75)]),
  start: CGPoint(x: 260, y: 780), end: CGPoint(x: 760, y: 260), options: [])

let url = URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL
let dest = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
