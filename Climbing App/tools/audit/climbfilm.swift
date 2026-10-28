import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// A whole climb, evenly sampled, under one crop held still across all of it,
/// so two climbs can be put side by side and ranked the way a person would.
///
/// The efficiency cuts are inherited numbers that cannot be placed without a
/// spread of graded climbs. What can be checked with five clips is whether the
/// order the engine puts them in is the order somebody watching them would.
enum ClimbFilm {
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
            guard let a = climbing.first?.time, let b = climbing.last?.time, b > a else { continue }
            var xs: [Double] = [], ys: [Double] = []
            for f in climbing {
                for id in JointID.allCases {
                    guard let p = f.joints[id], p.isUsable else { continue }
                    xs.append(p.x); ys.append(p.y)
                }
            }
            guard xs.count >= 40 else { continue }
            let padX = max(0.02, (xs.max()! - xs.min()!) * 0.06)
            let padY = max(0.02, (ys.max()! - ys.min()!) * 0.06)
            let x0 = max(0, xs.min()! - padX), x1 = min(1, xs.max()! + padX)
            let y0 = max(0, ys.min()! - padY), y1 = min(1, ys.max()! + padY)

            let asset = AVURLAsset(url: video)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.requestedTimeToleranceBefore = .zero
            gen.requestedTimeToleranceAfter = .zero
            gen.maximumSize = CGSize(width: 2160, height: 3840)

            let n = 10
            var tiles: [NSImage] = []
            for k in 0..<n {
                let t = a + (b - a) * Double(k) / Double(n - 1)
                guard let (cg, _) = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
                else { continue }
                let W = Double(cg.width), H = Double(cg.height)
                guard let crop = cg.cropping(to: CGRect(x: x0 * W, y: y0 * H,
                                                        width: (x1 - x0) * W,
                                                        height: (y1 - y0) * H)) else { continue }
                tiles.append(NSImage(cgImage: crop, size: NSSize(width: crop.width, height: crop.height)))
            }
            guard tiles.count >= 6 else { continue }
            let th = 460.0
            let tw = th * tiles[0].size.width / tiles[0].size.height
            let sheet = NSImage(size: NSSize(width: (tw + 3) * Double(tiles.count), height: th))
            sheet.lockFocus()
            NSColor.white.setFill()
            NSRect(x: 0, y: 0, width: sheet.size.width, height: th).fill()
            for (i, t) in tiles.enumerated() {
                t.draw(in: NSRect(x: (tw + 3) * Double(i), y: 0, width: tw, height: th))
            }
            sheet.unlockFocus()
            let file = "climb-\(name).png"
            if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
               let png = r.representation(using: .png, properties: [:]) {
                try png.write(to: out.appendingPathComponent(file))
                print(String(format: "  %@  %.1f-%.1fs", file, a, b))
            }
        }
    }
}
