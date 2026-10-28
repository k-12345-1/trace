import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// Every foot repositioning the app counts, cropped to the foot, before and
/// after, so each one can be agreed with or not.
enum FeetShot {
    static func run(_ name: String, out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let data = try Data(contentsOf: URL(fileURLWithPath: dir + name + ".json"))
        var frames = try JSONDecoder().decode([PoseFrame].self, from: data)
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let tracked = MetricsEngine.ascent(frames).filter { $0.meanConfidence > 0 && $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(tracked) else { return }

        // The shipping definition, so the pictures show what the app counts.
        struct Adj { let ankle: JointID; let from: (start: Double, end: Double, at: CGPoint)
                     let to: (start: Double, end: Double, at: CGPoint); let moved: Double }
        var owned: [Adj] = []
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let places = MetricsEngine.placements(of: ankle, in: tracked, torso: torso)
            guard places.count > 1 else { continue }
            for k in 1..<places.count {
                let a = places[k - 1], b = places[k]
                let moved = MetricsEngine.distance(a.at, b.at) / torso
                if moved >= MetricsEngine.footAdjustLeast && moved < MetricsEngine.footAdjustDistance
                    && b.start - a.end < MetricsEngine.footAdjustSeconds {
                    owned.append(Adj(ankle: ankle, from: a, to: b, moved: moved))
                }
            }
        }
        owned.sort { $0.to.start < $1.to.start }

        let asset = AVURLAsset(url: URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/"
                                        + name.replacingOccurrences(of: "katie", with: "IMG_") + ".mov"))
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero

        print("\n\(name): \(owned.count) counted repositionings")
        for (n, a) in owned.enumerated() {
            let ankle = a.ankle, t = a.to.start
            print(String(format: "  %d. %@ settled %.2f-%.2fs, lifted, settled again %.2f-%.2fs, %.2f torso lengths away (gap %.2fs)",
                         n + 1, ankle == .leftAnkle ? "left " : "right",
                         a.from.start, a.from.end, a.to.start, a.to.end, a.moved, a.to.start - a.from.end))

            var tiles: [NSImage] = []
            // The two moments the counter compared: settled on the first spot,
            // and settled on the second.
            for when in [(a.from.start + a.from.end) / 2, (a.to.start + a.to.end) / 2] {
                guard let (cg, _) = try? await gen.image(at: CMTime(seconds: when, preferredTimescale: 600))
                else { continue }
                let p = when < a.to.start ? a.from.at : a.to.at
                let W = Double(cg.width), H = Double(cg.height)
                let half = torso * 1.6
                let box = CGRect(x: (p.x - half) * W, y: (p.y - half) * H,
                                 width: half * 2 * W, height: half * 2 * H)
                    .integral.intersection(CGRect(x: 0, y: 0, width: W, height: H))
                guard box.width > 10, let crop = cg.cropping(to: box) else { continue }
                tiles.append(NSImage(cgImage: crop, size: NSSize(width: box.width, height: box.height)))
            }
            guard tiles.count == 2 else { continue }
            let side = 420.0
            let sheet = NSImage(size: NSSize(width: side * 2 + 8, height: side))
            sheet.lockFocus()
            NSColor.white.setFill()
            NSRect(x: 0, y: 0, width: side * 2 + 8, height: side).fill()
            for (i, tile) in tiles.enumerated() {
                tile.draw(in: NSRect(x: Double(i) * (side + 8), y: 0, width: side, height: side))
            }
            sheet.unlockFocus()
            if let tiff = sheet.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                let f = out.appendingPathComponent(String(format: "%@-foot%d-%@-%.2f.png",
                                                          name, n + 1,
                                                          ankle == .leftAnkle ? "L" : "R", t))
                try? png.write(to: f)
            }
        }
    }
}
