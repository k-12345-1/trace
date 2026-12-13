import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Scans the way the app does: from a point the climber taps.
///
/// Every other probe here feeds `detectHolds(in:color:)` a fixed palette
/// colour, which is a fixture, not what the app does. The app averages Lab in
/// a small patch around the tap and matches against that. The two can differ a
/// lot on a hold with a bright highlight and a dark shadow, so a palette-based
/// measurement says little about what a climber actually gets.
enum TapScan {
    static func run(_ names: [String]) {
        // wall:x:y, the tap normalised with the origin at top left.
        let spec = (names.first ?? "wall4:0.56:0.43").split(separator: ":").map(String.init)
        let wall = spec[0]
        let x = Double(spec[1]) ?? 0.5, y = Double(spec[2]) ?? 0.5
        guard let img = WallOutline.image(wall) else { print("no image"); return }
        let (holds, hex) = RouteScanner.detectHolds(in: img, sample: CGPoint(x: x, y: y))
        print("\(wall) tapped at \(x), \(y): colour \(hex), \(holds.count) holds")
        var covered = 0.0
        for (i, h) in holds.enumerated() {
            covered += h.rect.width * h.rect.height
            if i < 12 {
                print(String(format: "  %2d  at %.3f,%.3f  size %.3fx%.3f",
                             i, h.rect.midX, h.rect.midY, h.rect.width, h.rect.height))
            }
        }
        print(String(format: "  total boxed area %.4f of the picture", covered))

        let W = img.width, H = img.height
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        ctx.setLineWidth(max(4, Double(W) / 250))
        ctx.setStrokeColor(CGColor(red: 0, green: 1, blue: 0.2, alpha: 1))
        for h in holds {
            let r = h.rect
            ctx.stroke(CGRect(x: r.minX * Double(W), y: (1 - r.maxY) * Double(H),
                              width: r.width * Double(W), height: r.height * Double(H)))
        }
        // The tap itself, so the picture says where it was.
        ctx.setStrokeColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        ctx.strokeEllipse(in: CGRect(x: x * Double(W) - 18, y: (1 - y) * Double(H) - 18,
                                     width: 36, height: 36))
        if let out = ctx.makeImage(),
           let dest = CGImageDestinationCreateWithURL(
               URL(fileURLWithPath: "/tmp/tap_\(wall).png") as CFURL,
               UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, out, nil); CGImageDestinationFinalize(dest)
        }
    }
}
