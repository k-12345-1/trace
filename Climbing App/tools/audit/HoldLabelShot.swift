import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Numbers every hold of one route, so its type can be labelled by eye.
///
/// The hold types have never been scored, because nothing in this project
/// says what any hold actually is. The classifier picks the nearest of four
/// prototypes on four features read from a flat photograph, and whether that
/// is right has only ever been a matter of opinion.
///
/// This draws the holds with their index and what the classifier says, which
/// is what a ground truth has to be written against.
enum HoldLabelShot {
    static func run(_ names: [String]) {
        let spec = names.first ?? "wall4:pink"
        let parts = spec.split(separator: ":").map(String.init)
        let wall = parts[0], want = parts.count > 1 ? parts[1] : "pink"
        guard let img = WallOutline.image(wall) else { print("no image \(wall)"); return }
        guard let hex = WallOutline.palette[want] else { print("no colour \(want)"); return }
        let target = Lab(r: UInt8((hex >> 16) & 0xFF), g: UInt8((hex >> 8) & 0xFF), b: UInt8(hex & 0xFF))
        let holds = RouteScanner.detectHolds(in: img, color: target, tolerance: 30)
        guard !holds.isEmpty else { print("\(spec): no holds"); return }
        let feats = HoldShapeEngine.features(of: holds.map(\.rect), colour: target, in: img)

        let W = img.width, H = img.height
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        ctx.setLineWidth(max(3, Double(W) / 300))
        print("\(spec): \(holds.count) holds")
        for (i, h) in holds.enumerated() {
            let r = h.rect
            let box = CGRect(x: r.minX * Double(W), y: (1 - r.maxY) * Double(H),
                             width: r.width * Double(W), height: r.height * Double(H))
            ctx.setStrokeColor(CGColor(red: 0, green: 1, blue: 0.2, alpha: 1))
            ctx.stroke(box)
            // The index, big enough to read against a busy wall.
            let said = feats.indices.contains(i) ? feats[i].map {
                HoldShapeEngine.classify($0, prototypes: HoldShapeEngine.defaultPrototypes)
            } : nil
            print(String(format: "  %2d  at %.3f,%.3f  size %.2fx%.2f  guess %@",
                         i, r.midX, r.midY, r.width, r.height,
                         (said?.rawValue ?? "unread") as NSString))
            // A filled tag so the number reads: drawn as a box the index
            // count can be matched to in the printout above.
            let tag = CGRect(x: box.minX, y: box.maxY, width: 34, height: 26)
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.75))
            ctx.fill(tag)
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            // CoreGraphics text without a font is fiddly; draw the index as
            // a bar code of pips instead, which is unambiguous at any size.
            for p in 0..<min(i + 1, 20) {
                let px = tag.minX + 3 + Double(p % 10) * 3
                let py = tag.minY + 4 + Double(p / 10) * 6
                ctx.fill(CGRect(x: px, y: py, width: 2, height: 4))
            }
        }
        if let out = ctx.makeImage(),
           let dest = CGImageDestinationCreateWithURL(
               URL(fileURLWithPath: "/tmp/hl_\(wall)_\(want).png") as CFURL,
               UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, out, nil); CGImageDestinationFinalize(dest)
        }
    }
}
