import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// Whether a counted "reposition" stayed on one hold is a question about
/// holds, and Trace already has something that finds holds. This pulls a
/// frame where the climber is elsewhere on the wall, runs RouteScanner over
/// it, and asks which detected hold each foot was on at each end of the move.
enum FootHolds {
    static func run(_ spec: String, out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":").map(String.init)
        let name = p[0]
        let clean = Double(p[1]) ?? 0            // a time with no climber in the foot region
        let probes = p[2].split(separator: ",").compactMap { Double($0) }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 }
        guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.001 else { return }

        let digits = name.filter { $0.isNumber }
        let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 2160, height: 3840)
        guard let (wall, _) = try? await gen.image(at: CMTime(seconds: clean, preferredTimescale: 600))
        else { print("  no clean frame"); return }

        // Sample the colour under each foot position, so the scanner is
        // looking for holds of the colour the foot was actually on.
        var feet: [(t: Double, side: String, at: CGPoint)] = []
        for t in probes {
            guard let f = tracked.min(by: { abs($0.time - t) < abs($1.time - t) }) else { continue }
            for (id, side) in [(JointID.leftAnkle, "L"), (JointID.rightAnkle, "R")] {
                // The ankle sits above the shoe and the shoe is what is on
                // the hold, so the sample goes a third of a torso below it.
                if let q = f.pt(id) {
                    feet.append((f.time, side,
                                 CGPoint(x: q.x, y: min(1, q.y + torso * 0.33))))
                }
            }
        }
        guard !feet.isEmpty else { print("  no feet"); return }

        // One scan per distinct foot colour sample, unioned.
        var all: [RouteScanner.Hold] = []
        for s in feet {
            let (holds, hex) = RouteScanner.detectHolds(in: wall, sample: s.at, tolerance: 34)
            print(String(format: "    sample at %.2fs %@ (%@): %d holds", s.t, s.side, hex, holds.count))
            all += holds
        }
        // Which hold, if any, each foot sits inside or nearest to.
        func nearest(_ q: CGPoint) -> (Int, Double)? {
            var best: (Int, Double)?
            for (i, h) in all.enumerated() {
                let c = CGPoint(x: h.rect.midX, y: h.rect.midY)
                let d = hypot(q.x - c.x, q.y - c.y) / torso
                if h.rect.contains(q) { return (i, 0) }
                if best == nil || d < best!.1 { best = (i, d) }
            }
            return best
        }
        print("\n  which hold each foot was on")
        for s in feet {
            if let (i, d) = nearest(s.at) {
                let h = all[i]
                print(String(format: "    %.2fs %@  hold #%d at (%.3f, %.3f) size %.3f  %@",
                             s.t, s.side, i, h.rect.midX, h.rect.midY, h.rect.width,
                             d == 0 ? "ON IT" : String(format: "%.2f torsos away", d)))
            } else {
                print(String(format: "    %.2fs %@  no hold detected near it", s.t, s.side))
            }
        }
    }
}
