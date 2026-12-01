import Foundation
import CoreGraphics
import ImageIO
import AppKit

/// The scanner's hold outlines, drawn on the photograph they came from.
///
/// `Hold.outline` says in its doc comment that it is the convex hull of the
/// hold's pixels. It is not: `Component.outline` traces `smoothBoundary`,
/// which walks the real boundary and keeps concavities. The comment is stale
/// and it sent one reading of the chalk problem down the wrong path.
///
/// What chalk actually does is leave pixels that match neither test. `isChalk`
/// wants lightness over 62 and chroma under 40; a dusting over a saturated
/// hold lifts the lightness without pulling the chroma down that far, so the
/// pixel is too pale for the route's colour and too colourful for chalk, and
/// the traced boundary walks around it into the hold.
///
///     WALLOUT=gymwall:pink ./judge
enum WallOutline {
    static let palette: [String: UInt32] = [
        "blue": 0x4478B1, "green": 0x508F46, "pink": 0xF45CA5,
        "yellow": 0xF3D20F, "orange": 0xE8450F, "white": 0xE8E4D8,
        "purple": 0x6B4E9B, "red": 0xC0392B,
    ]

    static func image(_ name: String) -> CGImage? {
        let p = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/\(name).jpg"
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    static func run(_ spec: String) {
        let parts = spec.split(separator: ":").map(String.init)
        let name = parts.first ?? "gymwall"
        let want = parts.count > 1 ? parts[1] : "pink"
        guard let img = image(name) else { print("no image \(name)"); return }
        guard let hex = palette[want] else { print("no colour \(want)"); return }
        let target = Lab(r: UInt8((hex >> 16) & 0xFF), g: UInt8((hex >> 8) & 0xFF), b: UInt8(hex & 0xFF))
        let holds = RouteScanner.detectHolds(in: img, color: target, tolerance: 30)
        print("\(name) \(want): \(holds.count) holds")
        var traced = 0, pts = 0
        var area = 0.0
        for h in holds where !h.outline.isEmpty {
            traced += 1; pts += h.outline.count
            // Shoelace, in millionths of the frame, so chalk gained or lost
            // on a hold's edge is a number rather than an impression.
            var a = 0.0
            for i in h.outline.indices {
                let p = h.outline[i], q = h.outline[(i + 1) % h.outline.count]
                a += p.x * q.y - q.x * p.y
            }
            area += abs(a) / 2
        }
        print(String(format: "  outlines traced %d, mean %d points, area %.0f millionths",
                     traced, traced > 0 ? pts / traced : 0, area * 1e6))

        let w = img.width, h = img.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setLineWidth(max(2, CGFloat(w) / 500))
        ctx.setLineJoin(.round)
        for hold in holds {
            let o = hold.outline
            guard o.count >= 3 else { continue }
            // Normalised, origin top left; CoreGraphics draws origin bottom left.
            ctx.beginPath()
            for (i, p) in o.enumerated() {
                let q = CGPoint(x: p.x * Double(w), y: (1 - p.y) * Double(h))
                if i == 0 { ctx.move(to: q) } else { ctx.addLine(to: q) }
            }
            ctx.closePath()
            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95))
            ctx.setLineWidth(max(4, CGFloat(w) / 260)); ctx.strokePath()
            ctx.beginPath()
            for (i, p) in o.enumerated() {
                let q = CGPoint(x: p.x * Double(w), y: (1 - p.y) * Double(h))
                if i == 0 { ctx.move(to: q) } else { ctx.addLine(to: q) }
            }
            ctx.closePath()
            ctx.setStrokeColor(CGColor(red: 0.05, green: 0.9, blue: 1, alpha: 1))
            ctx.setLineWidth(max(2, CGFloat(w) / 520)); ctx.strokePath()
        }
        guard let out = ctx.makeImage() else { return }
        let dir = "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/scan"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let path = "\(dir)/\(name)-\(want).png"
        let rep = NSBitmapImageRep(cgImage: out)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        print("  wrote \(path)")
    }
}
