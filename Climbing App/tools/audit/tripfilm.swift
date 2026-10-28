import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// The round trip candidates, as film rather than as three stills.
///
/// The band between 0.30 and 0.75 torsos was labelled once from a start, a
/// peak and an end frame, and two of the five came out "ambiguous". Three
/// frames of a climber is a poor instrument for the question being asked,
/// which is whether a body went somewhere and came back: each frame was
/// cropped to the climber, so the one thing that had to be visible, the body
/// moving against the wall, was the one thing cropped out.
///
/// This holds the crop still across the whole excursion and draws the
/// neighbourhood it has to come back to onto every frame. Then "did she come
/// back" is something to look at rather than something to judge.
enum TripFilm {
    static func run(_ names: [String], out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var cands: [Cands.C] = []
        if ProcessInfo.processInfo.environment["REPORTED"] != nil {
            // The excursions the engine actually reports, rather than a
            // relaxed enumeration around the bar.
            for name in names {
                guard let d = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                      var fs = try? JSONDecoder().decode([PoseFrame].self, from: d) else { continue }
                fs = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                    PoseTracker.rejectingImpossibleMoves(fs)))
                guard let r = WasteEngine.read(frames: MetricsEngine.ascent(fs)) else { continue }
                for e in r.excursions {
                    cands.append(Cands.C(clip: name, start: e.start, peak: (e.start + e.end) / 2,
                                         end: e.end, amp: 0, travel: e.travel))
                }
            }
        } else {
            cands = Cands.all(names, low: 0.30, high: 0.75)
        }
        print("\n── \(cands.count) candidates, filmed ──")

        for (n, c) in cands.enumerated() {
            let digits = c.clip.filter { $0.isNumber }
            let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
            guard FileManager.default.fileExists(atPath: video.path) else {
                print("  \(c.clip) \(c.start)s: no footage"); continue
            }
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + c.clip + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let window = frames.filter { $0.time >= c.start - 0.05 && $0.time <= c.end + 0.05 }
            guard let torso = MetricsEngine.medianTorso(window), torso > 0.01,
                  let home = window.last(where: { $0.com != nil })?.com else { continue }

            let asset = AVURLAsset(url: video)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.requestedTimeToleranceBefore = .zero
            gen.requestedTimeToleranceAfter = .zero
            gen.maximumSize = CGSize(width: 2160, height: 3840)

            // One crop box for every tile, from every joint in the window, so
            // the wall stays put and the climber is what moves.
            var xs: [Double] = [], ys: [Double] = []
            for f in window {
                for id in JointID.allCases {
                    guard let p = f.joints[id], p.isUsable else { continue }
                    xs.append(p.x); ys.append(p.y)
                }
            }
            guard xs.count >= 20 else { print("  \(c.clip) \(c.start)s: too little pose"); continue }
            let padX = max(0.06, (xs.max()! - xs.min()!) * 0.22)
            let padY = max(0.04, (ys.max()! - ys.min()!) * 0.22)
            let x0 = max(0, xs.min()! - padX), x1 = min(1, xs.max()! + padX)
            let y0 = max(0, ys.min()! - padY), y1 = min(1, ys.max()! + padY)

            let steps = 8
            var tiles: [NSImage] = []
            for k in 0..<steps {
                let t = c.start + (c.end - c.start) * Double(k) / Double(steps - 1)
                guard let (cg, _) = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
                else { continue }
                let W = Double(cg.width), H = Double(cg.height)
                let box = CGRect(x: x0 * W, y: y0 * H, width: (x1 - x0) * W, height: (y1 - y0) * H)
                guard let crop = cg.cropping(to: box) else { continue }
                let cw = crop.width, ch = crop.height
                let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: cw, pixelsHigh: ch,
                                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                           isPlanar: false, colorSpaceName: .deviceRGB,
                                           bytesPerRow: 0, bitsPerPixel: 0)!
                let ctx = NSGraphicsContext(bitmapImageRep: rep)!
                NSGraphicsContext.current = ctx
                let g = ctx.cgContext
                g.draw(crop, in: CGRect(x: 0, y: 0, width: cw, height: ch))
                // Normalised, origin top left; this context is bottom left.
                func px(_ p: CGPoint) -> CGPoint {
                    CGPoint(x: (p.x - x0) * W, y: Double(ch) - (p.y - y0) * H)
                }
                // The neighbourhood the excursion has to return to. The engine
                // measures distance with hypot on normalised coordinates, so a
                // circle there is this ellipse here, and drawing it round would
                // be drawing a different bar than the one in the code.
                let h = px(home)
                let rx = WasteEngine.returnRadius * torso * W
                let ry = WasteEngine.returnRadius * torso * H
                g.setStrokeColor(NSColor.systemBlue.cgColor)
                g.setLineWidth(6)
                g.strokeEllipse(in: CGRect(x: h.x - rx, y: h.y - ry, width: rx * 2, height: ry * 2))
                g.setFillColor(NSColor.systemBlue.cgColor)
                g.fillEllipse(in: CGRect(x: h.x - 7, y: h.y - 7, width: 14, height: 14))

                if let f = window.min(by: { abs($0.time - t) < abs($1.time - t) }) {
                    g.setLineWidth(7)
                    g.setStrokeColor(NSColor.systemGreen.cgColor)
                    for (a, b) in Frames.bones {
                        guard let pa = f.joints[a], pa.isUsable,
                              let pb = f.joints[b], pb.isUsable else { continue }
                        g.move(to: px(CGPoint(x: pa.x, y: pa.y)))
                        g.addLine(to: px(CGPoint(x: pb.x, y: pb.y)))
                        g.strokePath()
                    }
                    if let com = f.com {
                        g.setFillColor(NSColor.systemRed.cgColor)
                        let p = px(com)
                        g.fillEllipse(in: CGRect(x: p.x - 13, y: p.y - 13, width: 26, height: 26))
                    }
                }
                NSGraphicsContext.current = nil
                tiles.append(NSImage(cgImage: rep.cgImage!, size: NSSize(width: cw, height: ch)))
            }
            guard tiles.count >= 4 else { print("  \(c.clip) \(c.start)s: no frames"); continue }

            let th = 460.0
            let tw = th * tiles[0].size.width / tiles[0].size.height
            let sheet = NSImage(size: NSSize(width: (tw + 4) * Double(tiles.count), height: th))
            sheet.lockFocus()
            NSColor.white.setFill()
            NSRect(x: 0, y: 0, width: sheet.size.width, height: th).fill()
            for (i, t) in tiles.enumerated() {
                t.draw(in: NSRect(x: (tw + 4) * Double(i), y: 0, width: tw, height: th))
            }
            sheet.unlockFocus()
            let name = String(format: "trip%d-%@-%.2f.png", n, c.clip, c.amp)
            if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
               let png = r.representation(using: .png, properties: [:]) {
                try png.write(to: out.appendingPathComponent(name))
                print(String(format: "  %@  amp %.2f  travelled %.2f  %.2f-%.2fs  %@",
                             name, c.amp, c.travel, c.start, c.end,
                             c.amp >= WasteEngine.minimumAmplitude ? "REPORTED" : "not reported"))
            }
        }
    }
}
