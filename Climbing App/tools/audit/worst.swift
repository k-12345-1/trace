import Foundation
import CoreGraphics

/// Nothing in the fixtures costs more than 0.500, so the worst two grades have
/// never been given to anything and the cuts between them have never been
/// exercised end to end. A climb can be made worse on purpose to find out
/// whether the top of the scale is reachable at all.
enum Worst {
    static func run() {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + "katie0673.json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let base = MetricsEngine.ascent(raw)
        guard let torso = MetricsEngine.medianTorso(base.filter { $0.com != nil }) else { return }

        func report(_ name: String, _ frames: [PoseFrame]) {
            let m = MetricsEngine.compute(frames: frames)
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: [], frames: frames)
            guard let e = EfficiencyEngine.read(climb) else { print("  \(name): not read"); return }
            print(String(format: "  %-34@ %-16@ cost %.3f", name, e.grade.label, e.cost))
            for p in e.components.sorted(by: { $0.contribution > $1.contribution }) {
                print(String(format: "      %-14@ %.2f x %.2f = %.3f", p.name, p.cost, p.weight, p.contribution))
            }
        }

        /// Shift a whole frame's joints and centre by a vector.
        func moved(_ f: PoseFrame, _ dx: Double, _ dy: Double) -> PoseFrame {
            var g = f
            g.joints = f.joints.mapValues { Joint(x: $0.x + dx, y: $0.y + dy, confidence: $0.confidence) }
            g.com = f.com.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
            return g
        }

        // When does a dip survive the ascent trim? A climb that dips and
        // returns to the same height, against one that dips and then goes
        // higher than it had been.
        func dip(higherAfter: Bool) -> [PoseFrame] {
            var out: [PoseFrame] = []
            var tt = base.first?.time ?? 0
            let st = max(1e-3, (base.last!.time - tt) / Double(max(1, base.count)))
            func push(_ fs: [PoseFrame], lift: Double) {
                for f in fs { var g = moved(f, 0, -lift); g.time = tt; tt += st; out.append(g) }
            }
            push(base, lift: 0)
            push(Array(base.reversed().dropFirst().dropLast()), lift: 0)
            push(base, lift: higherAfter ? torso * 1.5 : 0)
            return out
        }
        for (label, hi) in [("dips and returns to the same height", false),
                            ("dips and then climbs higher", true)] {
            let c = dip(higherAfter: hi)
            let kept = MetricsEngine.ascent(c)
            let m = MetricsEngine.compute(frames: c)
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: label, metrics: m, findings: [], frames: c)
            let e = EfficiencyEngine.read(climb)
            print(String(format: "  %-36@ built %d, ascent keeps %d (%.0f%%), round trips %@",
                         label, c.count, kept.count,
                         Double(kept.count) / Double(c.count) * 100,
                         e?.components.first { $0.name == "Round trips" }
                            .map { String(format: "%.0f%% of travel", $0.cost * EfficiencyEngine.wasteCeiling * 100) } ?? "not read"))
        }

        print("\n── is the top of the cost scale reachable? ──")
        report("the clip as recorded", base)

        // Wandering: between every pair of frames, a detour sideways and back.
        var wandering: [PoseFrame] = []
        for (i, f) in base.enumerated() {
            let swing = sin(Double(i) * 0.9) * torso * 0.9
            wandering.append(moved(f, swing, 0))
        }
        report("with the hips wandering", wandering)

        // Round trips: climb, down-climb the same line, climb it again. A
        // continuous path, because a body that teleports is not an excursion
        // and the detector is right to ignore one.
        var looping: [PoseFrame] = []
        var t = base.first?.time ?? 0
        let step = max(1e-3, (base.last!.time - t) / Double(max(1, base.count)))
        func append(_ fs: [PoseFrame]) {
            for f in fs { var g = f; g.time = t; t += step; looping.append(g) }
        }
        append(base)
        append(base.reversed().dropFirst().dropLast())
        append(base)
        let kept = MetricsEngine.ascent(looping)
        print(String(format: "  built %d frames over %.1fs; ascent keeps %d over %.1fs",
                     looping.count, looping.last!.time - looping.first!.time,
                     kept.count, (kept.last?.time ?? 0) - (kept.first?.time ?? 0)))
        report("climbed, down-climbed, climbed again", looping)

        // Everything at once: wandering, looping, and arms folded while still.
        var awful: [PoseFrame] = []
        t = base.first?.time ?? 0
        let legs = base + base.reversed().dropFirst().dropLast() + base
        for (i, f) in legs.enumerated() {
            do {
                var g = moved(f, sin(Double(i) * 0.9) * torso * 0.9, 0)
                g.time = t; t += step
                // Elbows folded to a right angle, hands where they were.
                for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                     (.rightShoulder, .rightElbow, .rightWrist)] {
                    guard let s = g.pt(sh), let w = g.pt(wr) else { continue }
                    let mid = CGPoint(x: (s.x + w.x)/2, y: (s.y + w.y)/2)
                    let dx = w.x - s.x, dy = w.y - s.y
                    let len = max(hypot(dx, dy), 1e-9)
                    g.joints[el] = Joint(x: Double(mid.x) + Double(-dy/len) * Double(len)/2,
                                         y: Double(mid.y) + Double(dx/len) * Double(len)/2,
                                         confidence: 0.9)
                }
                awful.append(g)
            }
        }
        report("all of it at once", awful)
    }
}
