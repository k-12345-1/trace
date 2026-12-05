import Foundation
import CoreGraphics
import ImageIO
import AppKit

/// The beta figure, drawn on the wall it is drawn on in the app.
///
/// A port of `BetaFigure`'s path building, so the figure can be looked at
/// without a simulator. It is for looking, not for shipping: when the app's
/// figure changes this has to change with it.
///
///     FIGSHOT=gymwall:green ./judge
enum FigureShot {
    static let ink = CGColor(red: 0x0F/255.0, green: 0x2C/255.0, blue: 0x5C/255.0, alpha: 1)
    static let casing = CGColor(red: 1, green: 1, blue: 1, alpha: 0.95)
    static let accent = CGColor(red: 0x01/255.0, green: 0x28/255.0, blue: 0xA1/255.0, alpha: 1)
    /// The body's fill: pale enough that the outlines on it are the drawing.
    static let wash = CGColor(red: 128/255.0, green: 148/255.0, blue: 208/255.0, alpha: 0.88)

    static func run(_ spec: String) {
        let parts = spec.split(separator: ":").map(String.init)
        let name = parts.first ?? "gymwall"
        let want = parts.count > 1 ? parts[1] : "green"
        guard let img = WallOutline.image(name), let hex = WallOutline.palette[want] else {
            print("no image or colour"); return
        }
        let target = Lab(r: UInt8((hex >> 16) & 0xFF), g: UInt8((hex >> 8) & 0xFF), b: UInt8(hex & 0xFF))
        let holds = RouteScanner.detectHolds(in: img, color: target, tolerance: 30)
        let rects = holds.map(\.rect)
        guard let line = LineEngine.read(holds: rects, outlines: holds.map(\.outline)) else {
            print("no line from \(holds.count) holds"); return
        }
        guard let seq = BetaEngine.read(line: line, shape: .average) else { print("no sequence"); return }
        print("\(name) \(want): \(holds.count) holds, \(seq.stances.count) stances, plan \(seq.plan != nil)")

        let w = img.width, h = img.height
        let rect = CGRect(x: 0, y: 0, width: Double(w), height: Double(h))
        // Three stances across the route, drawn on their own copy of the wall.
        let picks = [0, seq.stances.count / 2, seq.stances.count - 1]
        for (n, i) in picks.enumerated() where i < seq.stances.count {
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.draw(img, in: rect)
            // The app's y runs down the photo; CoreGraphics runs up.
            ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
            let ps = FigureGeometry.parts(seq.stances[i], rect: rect, span: seq.span, shape: seq.shape)
            let unit = rect.width * seq.span
            let line = max(1.2, unit * 0.007)
            // A white halo round the whole body first, to lift it off the
            // photograph, then each part filled and outlined in turn so the
            // boundaries inside the figure survive.
            ctx.setLineJoin(.round); ctx.setLineCap(.round)
            for part in ps {
                ctx.addPath(part.path); ctx.setStrokeColor(casing)
                ctx.setLineWidth(line * 3.4); ctx.strokePath()
            }
            for part in ps {
                ctx.addPath(part.path); ctx.setFillColor(wash); ctx.fillPath()
                ctx.addPath(part.path); ctx.setStrokeColor(ink)
                ctx.setLineWidth(line); ctx.strokePath()
            }
            guard let out = ctx.makeImage() else { continue }
            let dir = "/private/tmp/claude-501/-Users-katierobinson-Desktop-Lineage-Health/dfec78bb-da0f-4cc1-89f2-ee41b33963c3/scratchpad/fig"
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            let path = "\(dir)/\(name)-\(want)-\(n).png"
            try? NSBitmapImageRep(cgImage: out).representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: path))
            print("  wrote \(path)  (stance \(i))")
        }
    }
}
