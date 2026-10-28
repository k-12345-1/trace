import Foundation
import CoreGraphics

/// Five bands, and nothing has ever walked through them.
///
/// The cut points cannot be put where a coach would put them without a spread
/// of real climbs. What can be asked without one is whether the bands are
/// ordered, reachable, and spaced so that a climb getting steadily worse
/// passes through each of them rather than jumping two at a time or sticking.
enum Ladder {
    static func run() {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + "katie0673.json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let base = MetricsEngine.ascent(raw)
        guard let torso = MetricsEngine.medianTorso(base.filter { $0.com != nil }) else { return }

        /// One clip, made worse by a dial from 0 to 1: the hips wander wider,
        /// the arms fold further, and the climber stops for longer.
        func worse(_ k: Double) -> [PoseFrame] {
            var out: [PoseFrame] = []
            var t = base.first?.time ?? 0
            let step = max(1e-3, (base.last!.time - t) / Double(max(1, base.count)))
            for (i, f) in base.enumerated() {
                var g = f
                // A slow sway, about two seconds a cycle, which is a climber
                // drifting rather than a tracker shaking. The first version
                // of this used a seven frame period and every dial setting
                // past a tenth came out as the worst grade, which was a fact
                // about the synthetic and not about the scale.
                let swing = sin(Double(i) * 0.05) * torso * 1.2 * k
                g.joints = f.joints.mapValues { Joint(x: $0.x + swing, y: $0.y, confidence: $0.confidence) }
                g.com = f.com.map { CGPoint(x: $0.x + swing, y: $0.y) }
                // Elbows folded further toward a right angle as k rises.
                for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                     (.rightShoulder, .rightElbow, .rightWrist)] {
                    guard let s = g.pt(sh), let e = g.pt(el), let w = g.pt(wr) else { continue }
                    let mid = CGPoint(x: (s.x + w.x)/2, y: (s.y + w.y)/2)
                    let dx = w.x - s.x, dy = w.y - s.y
                    let len = max(hypot(dx, dy), 1e-9)
                    let bent = CGPoint(x: mid.x + -dy/len * len/2, y: mid.y + dx/len * len/2)
                    g.joints[el] = Joint(x: Double(e.x) + (Double(bent.x) - Double(e.x)) * k,
                                         y: Double(e.y) + (Double(bent.y) - Double(e.y)) * k,
                                         confidence: 0.9)
                }
                g.time = t; t += step
                out.append(g)
                // And a pause every so often, longer as k rises.
                if k > 0, i % 200 == 0 {
                    for _ in 0..<Int(k * 60) {
                        var h = g; h.time = t; t += step; out.append(h)
                    }
                }
            }
            return out
        }

        print("\n── one climb, made steadily worse ──")
        print("  dial   cost    grade")
        var seen: [String] = []
        for k in stride(from: 0.0, through: 1.0, by: 0.1) {
            let frames = worse(k)
            let m = MetricsEngine.compute(frames: frames)
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: "k", metrics: m, findings: [], frames: frames)
            guard let e = EfficiencyEngine.read(climb) else { print("  no reading at \(k)"); continue }
            print(String(format: "  %.1f   %.3f   %@", k, e.cost, e.grade.label))
            if seen.last != e.grade.label { seen.append(e.grade.label) }
        }
        print("  bands walked through, in order: " + seen.joined(separator: " -> "))
    }
}
