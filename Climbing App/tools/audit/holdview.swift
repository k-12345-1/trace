import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// The same patch of wall at several times, so the holds under a foot can be
/// seen at a moment when no foot is on them.
///
/// The box is fixed in normalised coordinates from a reference frame's ankle
/// positions, so every tile shows the same bit of wall.
enum HoldView {
    static func run(_ spec: String, out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":").map(String.init)
        let name = p[0]
        let anchor = Double(p[1]) ?? 0
        let times = p[2].split(separator: ",").compactMap { Double($0) }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 }
        guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.001 else { return }

        // The patch of wall the feet were in at the anchor time.
        let window = tracked.filter { abs($0.time - anchor) < 1.2 }
        var xs: [Double] = [], ys: [Double] = []
        for f in window {
            for id in [JointID.leftAnkle, JointID.rightAnkle] {
                guard let q = f.joints[id], q.isUsable else { continue }
                xs.append(q.x); ys.append(q.y)
            }
        }
        guard xs.count >= 4 else { print("  no ankles near \(anchor)"); return }
        let pad = torso * 0.9
        let x0 = max(0, xs.min()! - pad), x1 = min(1, xs.max()! + pad)
        let y0 = max(0, ys.min()! - pad), y1 = min(1, ys.max()! + pad)

        let digits = name.filter { $0.isNumber }
        let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 4096, height: 4096)

        var tiles: [NSImage] = []
        for t in times {
            guard let (cg, _) = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
            else { continue }
            let W = Double(cg.width), H = Double(cg.height)
            guard let crop = cg.cropping(to: CGRect(x: x0 * W, y: y0 * H,
                                                    width: (x1 - x0) * W,
                                                    height: (y1 - y0) * H)) else { continue }
            let cw = crop.width, ch = crop.height
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: cw, pixelsHigh: ch,
                                       bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                       isPlanar: false, colorSpaceName: .deviceRGB,
                                       bytesPerRow: 0, bitsPerPixel: 0)!
            let ctx = NSGraphicsContext(bitmapImageRep: rep)!
            NSGraphicsContext.current = ctx
            let g = ctx.cgContext
            g.draw(crop, in: CGRect(x: 0, y: 0, width: cw, height: ch))
            // Where each ankle was at this instant, if it is in shot.
            if let f = tracked.min(by: { abs($0.time - t) < abs($1.time - t) }) {
                for (id, col) in [(JointID.leftAnkle, NSColor.systemRed),
                                  (JointID.rightAnkle, NSColor.systemOrange)] {
                    guard let q = f.joints[id], q.isUsable else { continue }
                    let px = CGPoint(x: (q.x - x0) * W, y: Double(ch) - (q.y - y0) * H)
                    g.setStrokeColor(col.cgColor); g.setLineWidth(7)
                    g.strokeEllipse(in: CGRect(x: px.x - 20, y: px.y - 20, width: 40, height: 40))
                }
            }
            NSGraphicsContext.current = nil
            tiles.append(NSImage(cgImage: rep.cgImage!, size: NSSize(width: cw, height: ch)))
            print(String(format: "    %@ at %.2fs", name, t))
        }
        guard !tiles.isEmpty else { return }
        let th = 560.0
        let tw = th * tiles[0].size.width / tiles[0].size.height
        let sheet = NSImage(size: NSSize(width: (tw + 4) * Double(tiles.count), height: th))
        sheet.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: sheet.size.width, height: th).fill()
        for (i, t) in tiles.enumerated() {
            t.draw(in: NSRect(x: (tw + 4) * Double(i), y: 0, width: tw, height: th))
        }
        sheet.unlockFocus()
        if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
           let png = r.representation(using: .png, properties: [:]) {
            try png.write(to: out.appendingPathComponent("holds-\(name).png"))
            print("  wrote holds-\(name).png")
        }
    }
}
