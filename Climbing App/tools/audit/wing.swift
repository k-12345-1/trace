import Foundation
import CoreGraphics

/// Where is the elbow furthest off the line from shoulder to hand, on the
/// upward side, with the arm bent? If the clips contain a chicken wing, it is
/// at one of these moments, and the only way to find out is to look.
enum Wing {
    struct Hit { let t: Double; let side: String; let off: Double; let angle: Double; let still: Bool }

    static func best(_ name: String, top: Int) -> [Hit] {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return [] }
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let f = MetricsEngine.ascent(frames).filter { $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return [] }
        var hits: [Hit] = []
        for fr in f {
            for (sh, el, wr, side) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist, "left"),
                                       (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist, "right")] {
                guard let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) else { continue }
                let a = MetricsEngine.angle(at: e, from: s, to: w)
                guard a >= MetricsEngine.plausibleElbow, a < TechniqueEngine.flareBentBelow else { continue }
                let off = TechniqueEngine.elbowOffLine(shoulder: s, elbow: e, wrist: w) / torso
                guard off > 0 else { continue }
                hits.append(Hit(t: fr.time, side: side, off: off, angle: a, still: false))
            }
        }
        hits.sort { $0.off > $1.off }
        // One per second at most, so the list is moments and not frames.
        var picked: [Hit] = []
        for h in hits where !picked.contains(where: { abs($0.t - h.t) < 1.0 }) {
            picked.append(h)
            if picked.count >= top { break }
        }
        return picked
    }

    static func run(_ names: [String], top: Int) {
        print("\n── the most winged elbows in each clip ──")
        for n in names {
            let hits = best(n, top: top)
            print("  \(n): " + hits.map {
                String(format: "%.2fs %@ off %.2f bend %.0f", $0.t, $0.side, $0.off, $0.angle)
            }.joined(separator: " | "))
        }
    }
}
