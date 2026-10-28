import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// When a clip tracks in whole seconds and fails in whole seconds while the
/// climber stays equally visible, the question is what is different about the
/// picture, not about the climber. This crops both to the same region at full
/// detail and also measures how sharp that region is, because motion blur is
/// the obvious candidate and it is measurable rather than arguable.
enum Blur {
    static func run(_ name: String, out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              let raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        let digits = name.filter { $0.isNumber }
        let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 2160, height: 3840)

        // Sharpness over the climber, from the nearest frame that has one.
        func box(at t: Double) -> CGRect? {
            let near = raw.filter { abs($0.time - t) < 1.6 && $0.meanConfidence > 0.01 }
            var pts: [CGPoint] = []
            for f in near {
                for id in JointID.allCases {
                    if let p = f.joints[id], p.isUsable { pts.append(CGPoint(x: p.x, y: p.y)) }
                }
            }
            guard pts.count >= 8 else { return nil }
            let xs = pts.map(\.x), ys = pts.map(\.y)
            let pad = 0.03
            return CGRect(x: max(0, xs.min()! - pad), y: max(0, ys.min()! - pad),
                          width: min(1, xs.max()! - xs.min()! + pad * 2),
                          height: min(1, ys.max()! - ys.min()! + pad * 2))
        }

        /// Mean absolute difference between neighbouring pixels. A blurred
        /// picture has less of it.
        func sharpness(_ cg: CGImage) -> Double {
            let w = cg.width, h = cg.height
            guard let rep = NSBitmapImageRep(cgImage: cg).bitmapData else { return 0 }
            let spp = NSBitmapImageRep(cgImage: cg).samplesPerPixel
            let rowBytes = NSBitmapImageRep(cgImage: cg).bytesPerRow
            var total = 0.0, n = 0
            var y = 1
            while y < h - 1 {
                var x = 1
                while x < w - 1 {
                    let i = y * rowBytes + x * spp
                    let j = y * rowBytes + (x + 1) * spp
                    total += abs(Double(rep[i]) - Double(rep[j]))
                    n += 1
                    x += 2
                }
                y += 2
            }
            return n > 0 ? total / Double(n) : 0
        }

        var tiles: [NSImage] = []
        print("\n  \(name): sharpness over the climber")
        for t in stride(from: 1.0, through: 16.0, by: 1.0) {
            guard let b = box(at: t),
                  let (cg, _) = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
            else { continue }
            let W = Double(cg.width), H = Double(cg.height)
            guard let crop = cg.cropping(to: CGRect(x: b.minX * W, y: b.minY * H,
                                                    width: b.width * W, height: b.height * H))
            else { continue }
            let here = raw.filter { abs($0.time - t) < 0.5 }
            let dead = here.filter { $0.meanConfidence <= 0.01 }.count
            print(String(format: "    %4.1fs  sharpness %6.2f   %d of %d frames had no body",
                         t, sharpness(crop), dead, here.count))
            if t == 5 || t == 9 || t == 13 || t == 15 {
                tiles.append(NSImage(cgImage: crop, size: NSSize(width: crop.width, height: crop.height)))
            }
        }
        guard !tiles.isEmpty else { return }
        let th = 700.0
        let sheet = NSImage(size: NSSize(width: 700 * Double(tiles.count), height: th))
        sheet.lockFocus()
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: sheet.size.width, height: th).fill()
        for (i, t) in tiles.enumerated() {
            t.draw(in: NSRect(x: 700 * Double(i), y: 0, width: 690, height: th))
        }
        sheet.unlockFocus()
        if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
           let png = r.representation(using: .png, properties: [:]) {
            try png.write(to: out.appendingPathComponent("blur-\(name).png"))
            print("    wrote blur-\(name).png")
        }
    }
}
