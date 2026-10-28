import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// "Between moves" charges everything travelled beyond the straight line from
/// one position to the next. It is the only component that appears on all
/// five clips and it had never been looked at.
///
/// The worst move on each clip is filmed with the crop held still, the path
/// the centre of mass actually took drawn in red, and the straight line it is
/// charged against drawn in blue. The gap between them is the charge.
enum MoveFilm {
    static func run(_ names: [String], out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in names {
            let digits = name.filter { $0.isNumber }
            let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
            guard FileManager.default.fileExists(atPath: video.path) else {
                print("  \(name): no footage"); continue
            }
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            guard let r = MoveEngine.read(frames: tracked), let worst = r.moves.max(by: {
                $0.waste < $1.waste
            }) else { print("  \(name): no moves"); continue }
            print(String(format: "\n  %@: worst move %.2f-%.2fs, travelled %.3f direct %.3f, directness %.2f  (clip waste %.0f%%)",
                         name, worst.start, worst.end, worst.travelled, worst.direct,
                         worst.directness, r.waste * 100))

            let window = tracked.filter { $0.time >= worst.start - 0.1 && $0.time <= worst.end + 0.1 }
            guard window.count >= 4 else { continue }
            var xs: [Double] = [], ys: [Double] = []
            for f in window {
                for id in JointID.allCases {
                    guard let p = f.joints[id], p.isUsable else { continue }
                    xs.append(p.x); ys.append(p.y)
                }
            }
            guard xs.count >= 20 else { continue }
            let padX = max(0.05, (xs.max()! - xs.min()!) * 0.18)
            let padY = max(0.035, (ys.max()! - ys.min()!) * 0.18)
            let x0 = max(0, xs.min()! - padX), x1 = min(1, xs.max()! + padX)
            let y0 = max(0, ys.min()! - padY), y1 = min(1, ys.max()! + padY)
            let trail = window.compactMap { $0.com }

            let asset = AVURLAsset(url: video)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.requestedTimeToleranceBefore = .zero
            gen.requestedTimeToleranceAfter = .zero
            gen.maximumSize = CGSize(width: 2160, height: 3840)

            var tiles: [NSImage] = []
            for k in 0..<7 {
                let t = worst.start + (worst.end - worst.start) * Double(k) / 6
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
                func px(_ x: Double, _ y: Double) -> CGPoint {
                    CGPoint(x: (x - x0) * W, y: Double(ch) - (y - y0) * H)
                }
                guard let f = window.min(by: { abs($0.time - t) < abs($1.time - t) }) else { continue }
                g.setLineWidth(5)
                g.setStrokeColor(NSColor.systemGreen.withAlphaComponent(0.85).cgColor)
                for (u, v) in Frames.bones {
                    guard let pa = f.joints[u], pa.isUsable, let pb = f.joints[v], pb.isUsable
                    else { continue }
                    g.move(to: px(pa.x, pa.y)); g.addLine(to: px(pb.x, pb.y)); g.strokePath()
                }
                // The straight line it is charged against.
                g.setLineWidth(9)
                g.setStrokeColor(NSColor.systemBlue.cgColor)
                g.move(to: px(worst.from.x, worst.from.y))
                g.addLine(to: px(worst.to.x, worst.to.y))
                g.strokePath()
                // The path the centre of mass actually took.
                g.setLineWidth(7)
                g.setStrokeColor(NSColor.systemRed.cgColor)
                for (i, p) in trail.enumerated() {
                    let q = px(p.x, p.y)
                    if i == 0 { g.move(to: q) } else { g.addLine(to: q) }
                }
                g.strokePath()
                if let c = f.com {
                    g.setFillColor(NSColor.systemYellow.cgColor)
                    let q = px(c.x, c.y)
                    g.fillEllipse(in: CGRect(x: q.x - 14, y: q.y - 14, width: 28, height: 28))
                }
                NSGraphicsContext.current = nil
                tiles.append(NSImage(cgImage: rep.cgImage!, size: NSSize(width: cw, height: ch)))
            }
            guard tiles.count >= 4 else { continue }
            let th = 440.0
            let tw = th * tiles[0].size.width / tiles[0].size.height
            let sheet = NSImage(size: NSSize(width: (tw + 4) * Double(tiles.count), height: th))
            sheet.lockFocus()
            NSColor.white.setFill()
            NSRect(x: 0, y: 0, width: sheet.size.width, height: th).fill()
            for (i, t) in tiles.enumerated() {
                t.draw(in: NSRect(x: (tw + 4) * Double(i), y: 0, width: tw, height: th))
            }
            sheet.unlockFocus()
            let file = String(format: "move-%@-%.1f.png", name, worst.start)
            if let tiff = sheet.tiffRepresentation, let r2 = NSBitmapImageRep(data: tiff),
               let png = r2.representation(using: .png, properties: [:]) {
                try png.write(to: out.appendingPathComponent(file))
                print("    \(file)")
            }
        }
    }
}
