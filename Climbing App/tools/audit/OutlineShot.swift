import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Draws the outlines the app would draw, so their precision can be judged
/// against a picture rather than argued about.
///
/// Boxes say where a hold is; the outline says what shape it is, and only the
/// outline can be compared with what other apps put on a wall. This scans the
/// way the app does, from a tap, so what it draws is what a climber gets.
enum OutlineShot {
    static func run(_ names: [String]) {
        let spec = (names.first ?? "wall4:0.562:0.573").split(separator: ":").map(String.init)
        let wall = spec[0]
        let x = Double(spec.count > 1 ? spec[1] : "0.5") ?? 0.5
        let y = Double(spec.count > 2 ? spec[2] : "0.5") ?? 0.5
        guard let img = WallOutline.image(wall) else { print("no image"); return }
        let (rough, hex) = RouteScanner.detectHolds(in: img, sample: CGPoint(x: x, y: y))

        // What the climber actually sees. ScanScreen retraces the chosen
        // route a second time against every other colour on the wall, so a
        // pale pixel only joins when this route is the nearest of all of
        // them. detectHolds alone passes no rivals, which is a kinder test
        // than the app's and would flatter the outlines.
        let palette = RouteScanner.palette(in: img)
        let rivals = palette.map(\.lab)
        let tap = CGPoint(x: x, y: y)
        let mine = palette.first { s in s.holds.contains { $0.rect.contains(tap) } }
        report("without rivals", rough)
        // How wide a chalk gap has to be bridged before the trace stops
        // walking out and back along the neck it leaves. Swept rather than
        // picked: a close too wide rounds off the concavities that make an
        // outline worth drawing.
        var holds = rough
        for c in [2, 3, 4, 6, 8, 12] {
            guard let m = mine else { break }
            let h = RouteScanner.sharpened(rough, in: img, color: m.lab,
                                           against: rivals, close: c)
            report("close \(c)", h)
            if c == 2 { holds = h }
            if ProcessInfo.processInfo.environment["CLOSE"].flatMap(Int.init) == c { holds = h }
        }

        let W = img.width, H = img.height
        print("\(wall) tapped \(x),\(y): colour \(hex), \(holds.count) holds")

        // How much of each hold's box the outline actually fills. A traced
        // shape fills far less of its box than a rectangle does; a number near
        // 1 means the outline is still effectively the box.
        var fills: [Double] = []
        var pointCounts: [Int] = []
        for h in holds where h.outline.count >= 3 {
            let area = abs(shoelace(h.outline))
            let box = h.rect.width * h.rect.height
            if box > 0 { fills.append(area / box) }
            pointCounts.append(h.outline.count)
        }
        let noOutline = holds.filter { $0.outline.count < 3 }.count
        if !fills.isEmpty {
            let sorted = fills.sorted()
            print(String(format: "  outline fills %.0f%% of its box (median), range %.0f%%-%.0f%%",
                         sorted[sorted.count / 2] * 100, sorted.first! * 100, sorted.last! * 100))
            let pts = pointCounts.sorted()
            print("  outline points: median \(pts[pts.count / 2]), range \(pts.first!)-\(pts.last!)")
        }
        print("  \(noOutline) of \(holds.count) holds have no outline at all")

        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)

        let halo = max(7.0, Double(W) / 150)
        let line = max(3.0, Double(W) / 360)
        for h in holds {
            guard h.outline.count >= 3 else { continue }
            let path = CGMutablePath()
            for (i, p) in h.outline.enumerated() {
                let pt = CGPoint(x: p.x * Double(W), y: (1 - p.y) * Double(H))
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.closeSubpath()
            // White under colour, the way the reference apps draw it: the halo
            // is what makes an outline readable on a wall of any colour.
            ctx.addPath(path)
            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95))
            ctx.setLineWidth(halo)
            ctx.strokePath()
            ctx.addPath(path)
            ctx.setStrokeColor(CGColor(red: 0.1, green: 0.85, blue: 1, alpha: 1))
            ctx.setLineWidth(line)
            ctx.strokePath()
        }
        let out = "/tmp/outline_\(wall).png"
        if let made = ctx.makeImage(),
           let dest = CGImageDestinationCreateWithURL(
               URL(fileURLWithPath: out) as CFURL,
               UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, made, nil); CGImageDestinationFinalize(dest)
            print("  wrote \(out)")
        }
    }

    private static func report(_ title: String, _ holds: [RouteScanner.Hold]) {
        var fills: [Double] = []
        for h in holds where h.outline.count >= 3 {
            let box = h.rect.width * h.rect.height
            if box > 0 { fills.append(abs(shoelace(h.outline)) / box) }
        }
        let crossing = holds.filter { $0.outline.count >= 4 && selfCrosses($0.outline) }
        guard !fills.isEmpty else { print("  \(title): no outlines"); return }
        if !crossing.isEmpty {
            print("  \(title): \(crossing.count) of \(holds.count) outlines cross themselves")
        }
        let s = fills.sorted()
        print(String(format: "  %-22@ median fill %.0f%%, range %.0f%%-%.0f%%, %d of %d traced",
                     title as NSString, s[s.count / 2] * 100, s.first! * 100, s.last! * 100,
                     fills.count, holds.count))
    }

    /// A hold's outline is a simple loop. One that crosses itself is a trace
    /// that walked out along a spur and back, or one cut off by the step
    /// limit and closed with a chord straight across the hold.
    static func selfCrosses(_ p: [CGPoint]) -> Bool {
        let n = p.count
        guard n >= 4 else { return false }
        for i in 0..<n {
            let a1 = p[i], a2 = p[(i + 1) % n]
            guard i + 2 <= n - 1 else { continue }
            for j in (i + 2)...(n - 1) where !(i == 0 && j == n - 1) {
                if crosses(a1, a2, p[j], p[(j + 1) % n]) { return true }
            }
        }
        return false
    }

    private static func crosses(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Bool {
        func side(_ p: CGPoint, _ q: CGPoint, _ r: CGPoint) -> Int {
            let v = (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
            return v > 1e-12 ? 1 : (v < -1e-12 ? -1 : 0)
        }
        let d1 = side(a, b, c), d2 = side(a, b, d)
        let d3 = side(c, d, a), d4 = side(c, d, b)
        return d1 != d2 && d3 != d4 && d1 != 0 && d2 != 0 && d3 != 0 && d4 != 0
    }

    private static func shoelace(_ p: [CGPoint]) -> Double {
        var s = 0.0
        for i in 0..<p.count {
            let a = p[i], b = p[(i + 1) % p.count]
            s += a.x * b.y - b.x * a.y
        }
        return s / 2
    }
}
