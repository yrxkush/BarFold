import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [r/255, g/255, b/255, alpha])!
}
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n = size * scale
        let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.scaleBy(x: CGFloat(n) / 1024, y: CGFloat(n) / 1024)
        func shade(_ shape: CGPath, _ top: CGColor, _ bottom: CGColor, _ shadow: CGFloat) {
            let box = shape.boundingBox
            c.saveGState()
            c.setShadow(offset: CGSize(width: 0, height: -shadow/2), blur: shadow, color: rgb(4,20,68,0.32))
            c.setFillColor(bottom)
            c.addPath(shape); c.fillPath()
            c.restoreGState()
            c.saveGState(); c.addPath(shape); c.clip()
            let gradient = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: [0,1])!
            c.drawLinearGradient(gradient, start: CGPoint(x: box.midX, y: box.maxY), end: CGPoint(x: box.midX, y: box.minY), options: [])
            c.restoreGState()
        }
        let frame = CGPath(roundedRect: CGRect(x: 100,y: 100,width: 824,height: 824),cornerWidth: 188,cornerHeight: 188,transform: nil)
        shade(frame, rgb(87,174,255), rgb(36,49,197),32)
        c.setStrokeColor(rgb(237,251,255,0.42)); c.addPath(frame); c.setLineWidth(5); c.strokePath()
        func fold(_ y: CGFloat, _ a: CGColor, _ b: CGColor) {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 258,y: y+25))
            p.addQuadCurve(to: CGPoint(x: 258,y: y-25),control: CGPoint(x: 205,y: y))
            p.addLine(to: CGPoint(x: 477,y: y-141))
            p.addQuadCurve(to: CGPoint(x: 547,y: y-141),control: CGPoint(x: 512,y: y-159))
            p.addLine(to: CGPoint(x: 766,y: y-25))
            p.addQuadCurve(to: CGPoint(x: 766,y: y+25),control: CGPoint(x: 819,y: y))
            p.addLine(to: CGPoint(x: 547,y: y+141))
            p.addQuadCurve(to: CGPoint(x: 477,y: y+141),control: CGPoint(x: 512,y: y+159))
            p.closeSubpath()
            shade(p,a,b,22)
        }
        fold(387,rgb(28,77,216),rgb(125,181,254))
        fold(502,rgb(71,139,247),rgb(192,225,255))
        fold(617,rgb(255,255,255),rgb(223,249,255))
        c.setLineCap(.round); c.setLineJoin(.round); c.setLineWidth(36)
        c.setStrokeColor(rgb(52,102,229))
        c.move(to: CGPoint(x: 414,y: 641)); c.addLine(to: CGPoint(x: 512,y: 589)); c.addLine(to: CGPoint(x: 610,y: 641)); c.strokePath()
        let url = directory.appendingPathComponent("icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png")
        let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, c.makeImage()!, nil)
        guard CGImageDestinationFinalize(dest) else { fatalError("Icon creation failed") }
    }
}

// Store PNG representations directly in the standard ICNS chunk container.
func bigEndianSize(_ n: Int) -> Data {
    var length = UInt32(n).bigEndian
    return withUnsafeBytes(of: &length) { Data($0) }
}
let one = [(16,"icp4"),(32,"icp5"),(128,"ic07"),(256,"ic08"),(512,"ic09")]
let two = [(16,"ic11"),(32,"ic12"),(128,"ic13"),(256,"ic14"),(512,"ic10")]
var chunks = Data()
for (list, suffix) in [(one,""), (two,"@2x")] {
    for (n, type) in list {
        let png = try Data(contentsOf: directory.appendingPathComponent("icon_\(n)x\(n)\(suffix).png"))
        chunks.append(Data(type.utf8))
        chunks.append(bigEndianSize(png.count + 8))
        chunks.append(png)
    }
}
let result = Data("icns".utf8) + bigEndianSize(chunks.count+8) + chunks
try result.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
