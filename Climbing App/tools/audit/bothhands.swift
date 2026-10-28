import Foundation
import CoreGraphics

/// Is the other hand moving, which is what makes a lock-off a lock-off?
///
/// The detector rejects a span where both hands are still, on the grounds
/// that it is a rest rather than a lock-off. That test runs on the same
/// frame-to-frame stillness that reads a still hand as moving, so the
/// rejection can never happen and every rest is free to be called a
/// lock-off. This prints both wrists over a window under both readings,
/// alongside the elbow angles, so which of the two it is can be settled.
///
/// BOTHHANDS=clip:start:end
enum BothHands {
    static func run(_ spec: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":")
        let name = String(p[0]), a = Double(p[1]) ?? 0, b = Double(p[2]) ?? 1
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let times = f.map(\.time)
        let lw = ReachEngine.windowedJointSpeeds(of: .leftWrist, in: f, times: times, torso: torso)
        let rw = ReachEngine.windowedJointSpeeds(of: .rightWrist, in: f, times: times, torso: torso)
        let lf = TechniqueEngine.handStillnessForTesting(.leftWrist, in: f, torso: torso)
        let rf = TechniqueEngine.handStillnessForTesting(.rightWrist, in: f, torso: torso)
        print("\n── \(name) \(a)-\(b)s: both wrists, both readings ──")
        print(String(format: "   settleSpeed %.2f torsos/s; lockOffAngle %.0f; otherArmHanging %.0f",
                     ReachEngine.settleSpeed, TechniqueEngine.lockOffAngle,
                     TechniqueEngine.otherArmHanging))
        print("    t     Lwin  Lframe   Rwin  Rframe |  Lelb  Relb")
        var lStill = 0, rStill = 0, bothStill = 0, n = 0, lMissing = 0, rMissing = 0
        for i in f.indices where times[i] >= a && times[i] <= b {
            let le = angle(f[i], .leftShoulder, .leftElbow, .leftWrist)
            let re = angle(f[i], .rightShoulder, .rightElbow, .rightWrist)
            let lHas = f[i].pt(.leftWrist) != nil, rHas = f[i].pt(.rightWrist) != nil
            let ls = lHas && lw[i] < ReachEngine.settleSpeed
            let rs = rHas && rw[i] < ReachEngine.settleSpeed
            if !lHas { lMissing += 1 }
            if !rHas { rMissing += 1 }
            n += 1; if ls { lStill += 1 }; if rs { rStill += 1 }
            if ls && rs { bothStill += 1 }
            if i % 6 == 0 {
                print(String(format: "  %5.2f  %5.2f %@   %5.2f %@  | %5@ %5@",
                             times[i], lw[i], lf[i] ? "still" : "  -  ",
                             rw[i], rf[i] ? "still" : "  -  ",
                             le.map { String(format: "%.0f", $0) } ?? "-",
                             re.map { String(format: "%.0f", $0) } ?? "-"))
            }
        }
        print("  left wrist missing \(lMissing)/\(n) frames, right missing \(rMissing)/\(n)")
        print(String(format: "  windowed: left still %d/%d, right still %d/%d, BOTH still %d/%d (%.0f%%)",
                     lStill, n, rStill, n, bothStill, n, 100 * Double(bothStill) / Double(max(n, 1))))
        let lfn = (a...b).contains(0) ? 0 : f.indices.filter { times[$0] >= a && times[$0] <= b && lf[$0] }.count
        let rfn = f.indices.filter { times[$0] >= a && times[$0] <= b && rf[$0] }.count
        print("  frame to frame: left still \(lfn)/\(n), right still \(rfn)/\(n)")
    }

    static func angle(_ f: PoseFrame, _ s: JointID, _ e: JointID, _ w: JointID) -> Double? {
        guard let a = f.pt(s), let b = f.pt(e), let c = f.pt(w) else { return nil }
        return MetricsEngine.angle(at: b, from: a, to: c)
    }
}
