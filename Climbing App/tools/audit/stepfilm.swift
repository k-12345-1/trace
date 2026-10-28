import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// "Stepping too high" says a foot landed near hip height. That is a claim
/// about where two body parts were relative to each other, and it was checked
/// from one frame cropped to the climber, which is the instrument that was
/// already wrong about the round trips.
///
/// This films each step with the crop held still, draws the hip line the
/// measurement is taken against, and marks the ankle that moved. Then "did it
/// land near her hips" is something to look at.
enum StepFilm {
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
            let climbing = MetricsEngine.ascent(raw)
            guard let torso = MetricsEngine.medianTorso(climbing), torso > 0.01 else { continue }
            let all = TechniqueEngine.steps(in: climbing, torso: torso)
            print("\n  \(name): \(all.count) steps, \(all.filter(\.isHigh).count) called high")

            let asset = AVURLAsset(url: video)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.requestedTimeToleranceBefore = .zero
            gen.requestedTimeToleranceAfter = .zero
            gen.maximumSize = CGSize(width: 2160, height: 3840)

            for (n, step) in all.enumerated() {
                let a = step.time - 0.9, b = step.time + 0.5
                let window = climbing.filter { $0.time >= a && $0.time <= b }
                var xs: [Double] = [], ys: [Double] = []
                for f in window {
                    for id in JointID.allCases {
                        guard let p = f.joints[id], p.isUsable else { continue }
                        xs.append(p.x); ys.append(p.y)
                    }
                }
                guard xs.count >= 20 else { continue }
                let padX = max(0.05, (xs.max()! - xs.min()!) * 0.20)
                let padY = max(0.035, (ys.max()! - ys.min()!) * 0.20)
                let x0 = max(0, xs.min()! - padX), x1 = min(1, xs.max()! + padX)
                let y0 = max(0, ys.min()! - padY), y1 = min(1, ys.max()! + padY)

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
                    if let f = window.min(by: { abs($0.time - t) < abs($1.time - t) }) {
                        g.setLineWidth(6)
                        g.setStrokeColor(NSColor.systemGreen.cgColor)
                        for (p, q) in Frames.bones {
                            guard let pa = f.joints[p], pa.isUsable,
                                  let pb = f.joints[q], pb.isUsable else { continue }
                            g.move(to: px(pa.x, pa.y)); g.addLine(to: px(pb.x, pb.y)); g.strokePath()
                        }
                        // The hip line the step is measured against, and the
                        // band within which a landing counts as high.
                        let hips = [f.joints[.leftHip], f.joints[.rightHip]].compactMap { $0 }
                            .filter(\.isUsable)
                        if !hips.isEmpty {
                            let hy = hips.map(\.y).reduce(0, +) / Double(hips.count)
                            g.setLineWidth(5)
                            g.setStrokeColor(NSColor.systemBlue.cgColor)
                            let l = px(0, hy), r = px(1, hy)
                            g.move(to: CGPoint(x: 0, y: l.y)); g.addLine(to: CGPoint(x: Double(cw), y: r.y))
                            g.strokePath()
                            // highStepNearHips below the hips: at or above this
                            // line and the step is called high.
                            let by = hy + TechniqueEngine.highStepNearHips * torso
                            let bl = px(0, by)
                            g.setLineWidth(4)
                            g.setStrokeColor(NSColor.systemOrange.cgColor)
                            g.setLineDash(phase: 0, lengths: [18, 12])
                            g.move(to: CGPoint(x: 0, y: bl.y)); g.addLine(to: CGPoint(x: Double(cw), y: bl.y))
                            g.strokePath()
                            g.setLineDash(phase: 0, lengths: [])
                        }
                        if let ank = f.joints[step.ankle], ank.isUsable {
                            g.setFillColor(NSColor.systemRed.cgColor)
                            let p = px(ank.x, ank.y)
                            g.fillEllipse(in: CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32))
                        }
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
                let file = String(format: "step%d-%@-%.2fs-%@.png", n, name, step.time,
                                  step.isHigh ? "HIGH" : "ordinary")
                if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
                   let png = r.representation(using: .png, properties: [:]) {
                    try png.write(to: out.appendingPathComponent(file))
                    print(String(format: "    %@  belowHips %@  beforeThrow %@", file,
                                 step.belowHips.map { String(format: "%.2f", $0) } ?? "nil",
                                 step.beforeThrow ? "yes" : "no"))
                }
            }
        }
    }
}
