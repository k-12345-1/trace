import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// "Imprecise feet" counts a foot that moved again after it had landed. Each
/// one is filmed with the crop held still, both ankles dotted, and a ring
/// around where the foot was at the start of the episode the size of the
/// distance that decides whether a move is a fidget or a new hold.
enum FootFilm {
    static func run(_ spec: String, out: URL) async throws {
        let bits = spec.split(separator: ":").map(String.init)
        let only = bits.count > 1 ? bits[1].split(separator: ",").compactMap { Double($0) } : []
        try await go(bits[0], only: only, out: out)
    }

    static func go(_ name: String, only: [Double], out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let digits = name.filter { $0.isNumber }
        let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        guard FileManager.default.fileExists(atPath: video.path) else {
            print("  \(name): no footage"); return
        }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let climbing = MetricsEngine.ascent(raw)
        let tracked = climbing.filter { $0.meanConfidence > 0 && $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.01 else { return }
        let times = only.isEmpty ? MetricsEngine.footAdjustmentTimes(frames: tracked) : only
        print("\n  \(name): filming \(times.count) moment(s)")

        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 2160, height: 3840)

        for (n, at) in times.enumerated() {
            let a = at - 0.7, b = at + 0.7
            let window = tracked.filter { $0.time >= a && $0.time <= b }
            guard window.count >= 4 else { continue }
            var xs: [Double] = [], ys: [Double] = []
            // ZOOM crops to the feet alone, so the holds under them are big
            // enough to see. Whether a move went to a new hold is a question
            // about the holds, and at full-body size they are a few pixels.
            let zoom = ProcessInfo.processInfo.environment["ZOOM"] != nil
            let ids = zoom ? [JointID.leftAnkle, .rightAnkle]
                           : JointID.allCases
            for f in window {
                for id in ids {
                    guard let p = f.joints[id], p.isUsable else { continue }
                    xs.append(p.x); ys.append(p.y)
                }
            }
            guard xs.count >= 8 else { continue }
            let padX = max(zoom ? 0.015 : 0.05, (xs.max()! - xs.min()!) * 0.10)
            let padY = max(zoom ? 0.01 : 0.035, (ys.max()! - ys.min()!) * 0.10)
            let x0 = max(0, xs.min()! - padX), x1 = min(1, xs.max()! + padX)
            let y0 = max(0, ys.min()! - padY), y1 = min(1, ys.max()! + padY)
            // Where each foot was when the episode began.
            let first = window.first!
            var anchors: [CGPoint] = []
            for id in [JointID.leftAnkle, JointID.rightAnkle] {
                if let p = first.joints[id], p.isUsable {
                    anchors.append(CGPoint(x: p.x, y: p.y))
                }
            }

            var tiles: [NSImage] = []
            for k in 0..<7 {
                let t = a + (b - a) * Double(k) / 6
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
                g.setStrokeColor(NSColor.systemGreen.cgColor)
                for (u, v) in Frames.bones {
                    guard let pa = f.joints[u], pa.isUsable, let pb = f.joints[v], pb.isUsable
                    else { continue }
                    g.move(to: px(pa.x, pa.y)); g.addLine(to: px(pb.x, pb.y)); g.strokePath()
                }
                // Where each foot started, at the size that separates a
                // fidget from a move to a new hold.
                let rx = MetricsEngine.footAdjustDistance * torso * W
                let ry = MetricsEngine.footAdjustDistance * torso * H
                g.setLineWidth(5)
                g.setStrokeColor(NSColor.systemBlue.cgColor)
                for p in anchors {
                    let q = px(p.x, p.y)
                    g.strokeEllipse(in: CGRect(x: q.x - rx, y: q.y - ry, width: rx * 2, height: ry * 2))
                }
                for id in [JointID.leftAnkle, JointID.rightAnkle] {
                    guard let p = f.joints[id], p.isUsable else { continue }
                    g.setFillColor((id == .leftAnkle ? NSColor.systemRed : NSColor.systemOrange).cgColor)
                    let q = px(p.x, p.y)
                    g.fillEllipse(in: CGRect(x: q.x - 15, y: q.y - 15, width: 30, height: 30))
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
            let file = String(format: "foot%d-%@-%.2fs.png", n, name, at)
            if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
               let png = r.representation(using: .png, properties: [:]) {
                try png.write(to: out.appendingPathComponent(file))
                print("    \(file)")
            }
        }
    }
}
