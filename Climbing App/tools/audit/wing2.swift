import Foundation
import CoreGraphics

/// Wing both elbows over one stretch of a real clip and report each arm's
/// spans, to see whether a two-arm overlap can be produced at all here.
enum TwoWing {
    static func wing(_ frames: [PoseFrame], arm: (JointID, JointID, JointID),
                     from: Double, to: Double, torso: Double, by: Double) -> [PoseFrame] {
        var out = frames
        var anchor: Joint?
        for i in out.indices where out[i].time >= from && out[i].time <= to {
            guard let s = out[i].pt(arm.0), out[i].pt(arm.2) != nil else { continue }
            if anchor == nil { anchor = out[i].joints[arm.2] }
            out[i].joints[arm.2] = anchor
            guard let w = out[i].pt(arm.2) else { continue }
            let mid = CGPoint(x: (s.x + w.x) / 2, y: (s.y + w.y) / 2)
            let dx = w.x - s.x, dy = w.y - s.y
            let len = max(hypot(dx, dy), 1e-9)
            let sign: Double = dx >= 0 ? 1 : -1
            let n = CGPoint(x: -dy / len * sign, y: dx / len * sign)
            out[i].joints[arm.1] = Joint(x: Double(mid.x) - Double(n.x) * torso * by,
                                         y: Double(mid.y) - Double(n.y) * torso * by,
                                         confidence: 0.9)
        }
        return out
    }

    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let R = (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)
        let L = (JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist)
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw)
            guard let torso = MetricsEngine.medianTorso(f), let t0 = f.first?.time else { continue }
            for startOff in [2.0, 4.0, 6.0] {
                let a = t0 + startOff, b = a + 2.5
                let rOnly = TechniqueEngine.read(frames: wing(f, arm: R, from: a, to: b, torso: torso, by: 0.6))
                let lOnly = TechniqueEngine.read(frames: wing(f, arm: L, from: a, to: b, torso: torso, by: 0.6))
                let twoArm = wing(wing(f, arm: R, from: a, to: b, torso: torso, by: 0.6),
                                  arm: L, from: a, to: b, torso: torso, by: 0.6)
                let bt = TechniqueEngine.read(frames: twoArm)
                let rawSum = bt.flares.reduce(0) { $0 + $1.duration }
                print(String(format: "%-10@ +%.0fs  right %.2fs  left %.2fs  |  both: raw spans %d summing %.2fs, merged %d at %.2fs",
                             name, startOff, rOnly.flaredSeconds, lOnly.flaredSeconds,
                             bt.flares.count, rawSum, bt.flareStretches.count, bt.flaredSeconds))
            }
        }
    }
}
