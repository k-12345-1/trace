import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// Any window of any clip, filmed with the crop held still.
///
/// WINDOWFILM=clip:start:end[:tiles]. The skeleton is drawn, both elbow
/// angles are printed per tile, and the arms are picked out so a claim about
/// where the arms were can be looked at rather than believed.
enum WindowFilm {
    static func run(_ spec: String, out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":")
        let name = String(p[0])
        let a = Double(p[1]) ?? 0, b = Double(p[2]) ?? 1
        let n = p.count > 3 ? (Int(p[3]) ?? 8) : 8
        let digits = name.filter { $0.isNumber }
        let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        guard FileManager.default.fileExists(atPath: video.path) else {
            print("  \(name): no footage"); return
        }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let window = MetricsEngine.ascent(raw).filter { $0.time >= a - 0.05 && $0.time <= b + 0.05 }
        guard window.count >= 4 else { print("  \(name): nothing in that window"); return }

        var xs: [Double] = [], ys: [Double] = []
        for f in window {
            for id in JointID.allCases {
                guard let q = f.joints[id], q.isUsable else { continue }
                xs.append(q.x); ys.append(q.y)
            }
        }
        guard xs.count >= 20 else { print("  too little pose"); return }
        let padX = max(0.05, (xs.max()! - xs.min()!) * 0.20)
        let padY = max(0.035, (ys.max()! - ys.min()!) * 0.20)
        let x0 = max(0, xs.min()! - padX), x1 = min(1, xs.max()! + padX)
        let y0 = max(0, ys.min()! - padY), y1 = min(1, ys.max()! + padY)

        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 2160, height: 3840)

        func angle(_ f: PoseFrame, _ s: JointID, _ e: JointID, _ w: JointID) -> Double? {
            guard let a = f.joints[s], a.isUsable, let b = f.joints[e], b.isUsable,
                  let c = f.joints[w], c.isUsable else { return nil }
            let v1 = CGPoint(x: a.x - b.x, y: a.y - b.y)
            let v2 = CGPoint(x: c.x - b.x, y: c.y - b.y)
            let d = Double(v1.x * v2.x + v1.y * v2.y)
            let m = Double(hypot(v1.x, v1.y) * hypot(v2.x, v2.y))
            guard m > 0 else { return nil }
            let c0 = Double(max(-1, min(1, d / m)))
            return acos(c0) * 180 / .pi
        }

        var tiles: [NSImage] = []
        for k in 0..<n {
            let t = a + (b - a) * Double(k) / Double(n - 1)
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
            g.setLineWidth(6)
            g.setStrokeColor(NSColor.systemGreen.cgColor)
            for (u, v) in Frames.bones {
                guard let pa = f.joints[u], pa.isUsable, let pb = f.joints[v], pb.isUsable
                else { continue }
                g.move(to: px(pa.x, pa.y)); g.addLine(to: px(pb.x, pb.y)); g.strokePath()
            }
            // The arms again, thicker, so the bend is the thing you see.
            g.setLineWidth(12)
            g.setStrokeColor(NSColor.systemRed.cgColor)
            for (u, v) in [(JointID.leftShoulder, JointID.leftElbow), (.leftElbow, .leftWrist),
                           (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist)] {
                guard let pa = f.joints[u], pa.isUsable, let pb = f.joints[v], pb.isUsable
                else { continue }
                g.move(to: px(pa.x, pa.y)); g.addLine(to: px(pb.x, pb.y)); g.strokePath()
            }
            NSGraphicsContext.current = nil
            tiles.append(NSImage(cgImage: rep.cgImage!, size: NSSize(width: cw, height: ch)))
            let l = angle(f, .leftShoulder, .leftElbow, .leftWrist)
            let r = angle(f, .rightShoulder, .rightElbow, .rightWrist)
            // Rising or falling, because a deadpoint claim is about which.
            let rise: String = {
                guard let c = f.com,
                      let prev = window.last(where: { $0.time < f.time - 0.08 && $0.com != nil }),
                      let p = prev.com else { return "-" }
                // Normalised y runs down the picture, so a smaller y is higher.
                let dy = (p.y - c.y) / (f.time - prev.time)
                return String(format: "%+.3f/s %@", dy, dy > 0.004 ? "RISING" : dy < -0.004 ? "falling" : "level")
            }()
            print(String(format: "    tile %d  t=%.2f  com %@  left %@  right %@", k + 1, f.time, rise,
                         l.map { String(format: "%.0f", $0) } ?? "-",
                         r.map { String(format: "%.0f", $0) } ?? "-"))
        }
        guard tiles.count >= 3 else { print("  no frames"); return }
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
        let file = String(format: "win-%@-%.1f-%.1f.png", name, a, b)
        if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
           let png = r.representation(using: .png, properties: [:]) {
            try png.write(to: out.appendingPathComponent(file))
            print("  wrote \(file)")
        }
    }
}
