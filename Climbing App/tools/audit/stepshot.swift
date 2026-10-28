import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// The steps to new holds, before and after, cropped to the foot.
enum StepShot {
    static func run(_ name: String, out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let data = try Data(contentsOf: URL(fileURLWithPath: dir + name + ".json"))
        var frames = try JSONDecoder().decode([PoseFrame].self, from: data)
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let f = MetricsEngine.ascent(frames)
        guard let torso = MetricsEngine.medianTorso(f) else { return }
        let steps = TechniqueEngine.steps(in: f, torso: torso)
        let asset = AVURLAsset(url: URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_"
                                        + name.replacingOccurrences(of: "katie", with: "") + ".mov"))
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        print("\n\(name): \(steps.count) steps to a new hold")
        for (n, st) in steps.enumerated() {
            let places = MetricsEngine.placements(of: st.ankle, in: f, torso: torso)
            guard let landed = places.first(where: { abs($0.start - st.time) < 0.25 }),
                  let before = places.last(where: { $0.end <= landed.start }) else { continue }
            let moved = MetricsEngine.distance(before.at, landed.at) / torso
            print(String(format: "  %d. %@ at %.2fs, moved %.2f torso lengths%@",
                         n + 1, st.ankle == .leftAnkle ? "left " : "right", st.time, moved,
                         st.isHigh ? "  HIGH STEP" : ""))
            var tiles: [NSImage] = []
            for (when, p) in [((before.start + before.end) / 2, before.at),
                              ((landed.start + landed.end) / 2, landed.at)] {
                guard let (cg, _) = try? await gen.image(at: CMTime(seconds: when, preferredTimescale: 600))
                else { continue }
                let W = Double(cg.width), H = Double(cg.height), half = torso * 2.0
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
            NSColor.white.setFill(); NSRect(x: 0, y: 0, width: side * 2 + 8, height: side).fill()
            for (i, t) in tiles.enumerated() {
                t.draw(in: NSRect(x: Double(i) * (side + 8), y: 0, width: side, height: side))
            }
            sheet.unlockFocus()
            if let tiff = sheet.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: out.appendingPathComponent(
                    String(format: "%@-step%d-%@-%.2f.png", name, n + 1,
                           st.ankle == .leftAnkle ? "L" : "R", st.time)))
            }
        }
    }
}
