import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

/// Draws what the scan screen will show: the retraced outline of every hold
/// on one route, with the start and finish stickers named and the shape
/// called where the call is clear enough to print.
///
/// The badges are SwiftUI on the phone, so this redraws them rather than
/// screenshots them. It runs the same engines in the same order as
/// ScanScreen, so what it shows is what the screen will show.
enum ScanShot {
    static func run(_ specs: [String]) {
        for spec in specs.isEmpty ? ["wall4"] : specs { one(spec) }
    }

    private static func one(_ spec: String) {
        let parts = spec.split(separator: ":").map(String.init)
        let wall = parts[0]
        guard let img = WallOutline.image(wall) else { print("\(wall): no image"); return }

        let writing = waitFor { await RouteScanner.readTags(in: img) }
        var swatches = RouteScanner.palette(in: img)
        swatches = RouteScanner.withoutStickers(swatches, text: writing.text)
        swatches = RouteScanner.splitSameColorRoutes(swatches, tags: writing.tags)

        // Either the route under a given tap, or every route with a sticker.
        let wanted: [RouteScanner.Swatch]
        if parts.count >= 3, let x = Double(parts[1]), let y = Double(parts[2]) {
            let tap = CGPoint(x: x, y: y)
            wanted = swatches.filter { s in s.holds.contains { $0.rect.contains(tap) } }
        } else {
            wanted = Array(swatches.prefix(8))
        }

        for s in wanted {
            let others = swatches.filter { $0.id != s.id }.flatMap { $0.holds.map(\.rect) }
            let ground = Bitmap(img, targetWidth: RouteScanner.workingWidth)
                .map { RouteScanner.groundColors(in: $0) } ?? []
            let rivals = swatches.map(\.lab) + ground
            let crisp = RouteScanner.sharpened(s.holds, in: img, color: s.lab, against: rivals)
            let mine = crisp.map(\.rect)
            let starts = Set(CoverageEngine.startHolds(holds: mine, tags: writing.tags, others: others))
            let finishes = Set(CoverageEngine.finishHolds(holds: mine, tags: writing.tags, others: others))

            print("\(wall) \(s.hex): \(crisp.count) holds, "
                  + "\(starts.count) start, \(finishes.count) finish")
            draw(wall: wall, img: img, holds: crisp, hex: s.hex,
                 starts: starts, finishes: finishes)
        }
    }

    private static func waitFor<T>(_ work: @escaping () async -> T) -> T {
        let sem = DispatchSemaphore(value: 0)
        var out: T?
        Task { out = await work(); sem.signal() }
        sem.wait()
        return out!
    }

    private static func draw(wall: String, img: CGImage, holds: [RouteScanner.Hold],
                             hex: String, starts: Set<Int>, finishes: Set<Int>) {
        let W = img.width, H = img.height
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))

        let route = colour(hex)
        let scale = Double(max(W, H)) / 1200.0

        for (i, hold) in holds.enumerated() {
            guard hold.outline.count >= 3 else { continue }
            let path = CGMutablePath()
            for (j, p) in hold.outline.enumerated() {
                let pt = CGPoint(x: p.x * Double(W), y: (1 - p.y) * Double(H))
                if j == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.closeSubpath()
            // Cased, the way the screen draws it, so it reads on any wall.
            ctx.setLineJoin(.round)
            ctx.addPath(path)
            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.9))
            ctx.setLineWidth(5 * scale)
            ctx.strokePath()
            ctx.addPath(path)
            ctx.setStrokeColor(route)
            ctx.setLineWidth(2.6 * scale)
            ctx.strokePath()

            // The badge sits above the hold's box.
            var pills: [(String, CGColor, CGColor)] = []
            if starts.contains(i) {
                pills.append(("START", CGColor(red: 0.13, green: 0.6, blue: 0.3, alpha: 1),
                              CGColor(red: 1, green: 1, blue: 1, alpha: 1)))
            } else if finishes.contains(i) {
                pills.append(("FINISH", CGColor(red: 0.85, green: 0.35, blue: 0.1, alpha: 1),
                              CGColor(red: 1, green: 1, blue: 1, alpha: 1)))
            }
            guard !pills.isEmpty else { continue }

            var x = hold.rect.midX * Double(W)
            let y = (1 - hold.rect.minY) * Double(H) + 7 * scale
            let widths = pills.map { textWidth($0.0, size: 11 * scale) + 11 * scale }
            x -= (widths.reduce(0, +) + Double(pills.count - 1) * 4 * scale) / 2
            for (n, pill) in pills.enumerated() {
                let w = widths[n], h = 17 * scale
                let box = CGRect(x: x, y: y, width: w, height: h)
                ctx.setFillColor(pill.1)
                ctx.addPath(CGPath(roundedRect: box, cornerWidth: h / 2, cornerHeight: h / 2,
                                   transform: nil))
                ctx.fillPath()
                text(pill.0, in: ctx, at: CGPoint(x: x + 5.5 * scale, y: y + 4.5 * scale),
                     size: 11 * scale, colour: pill.2)
                x += w + 4 * scale
            }
        }

        guard let out = ctx.makeImage() else { return }
        let path = "/tmp/scan_\(wall)_\(hex.dropFirst()).png"
        guard let dst = CGImageDestinationCreateWithURL(
            URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return }
        CGImageDestinationAddImage(dst, out, nil)
        CGImageDestinationFinalize(dst)
        print("   wrote \(path)")
    }

    private static func line(_ s: String, size: Double) -> CTLine {
        let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, size, nil)
        return CTLineCreateWithAttributedString(
            NSAttributedString(string: s, attributes: [.font: font]) as CFAttributedString)
    }

    private static func textWidth(_ s: String, size: Double) -> Double {
        CTLineGetTypographicBounds(line(s, size: size), nil, nil, nil)
    }

    private static func text(_ s: String, in ctx: CGContext, at p: CGPoint,
                             size: Double, colour: CGColor) {
        let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, size, nil)
        let l = CTLineCreateWithAttributedString(NSAttributedString(
            string: s, attributes: [.font: font, .foregroundColor: colour]) as CFAttributedString)
        ctx.textPosition = p
        CTLineDraw(l, ctx)
    }

    private static func colour(_ hex: String) -> CGColor {
        var v: UInt64 = 0
        Scanner(string: String(hex.dropFirst())).scanHexInt64(&v)
        return CGColor(red: Double((v >> 16) & 0xFF) / 255,
                       green: Double((v >> 8) & 0xFF) / 255,
                       blue: Double(v & 0xFF) / 255, alpha: 1)
    }
}
