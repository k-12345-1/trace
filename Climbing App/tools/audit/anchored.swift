import Foundation
import CoreGraphics

/// A different way to ask whether a hand has landed.
///
/// The settle detector asks how fast the wrist is moving. On climb0514's left
/// hand that reads as moving while the arm is visibly extended on the hold,
/// because the tracked point wanders. Speed cannot tell wander from travel.
///
/// Displacement from the wrist's own recent median can: a point jittering
/// around a fixed spot stays near its median, and a point crossing the wall
/// does not. This prints both so they can be compared over a contact.
enum Anchored {
    static func run(_ spec: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":").map(String.init)
        let name = p[0]
        let a = Double(p[1]) ?? 0, b = Double(p[2]) ?? 1
        let side: JointID = p.count > 3 && p[3] == "R" ? .rightWrist : .leftWrist
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 }
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let times = f.map(\.time)
        let windowed = ReachEngine.windowedJointSpeeds(of: side, in: f, times: times, torso: torso)
        let half = 0.10   // the same half-window the speed uses

        func median(_ v: [Double]) -> Double { v.isEmpty ? 0 : v.sorted()[v.count / 2] }
        print(String(format: "\n── %@ %@ wrist: speed against spread about its own median ──",
                     name, side == .leftWrist ? "left" : "right"))
        for (i, fr) in f.enumerated() where fr.time >= a && fr.time <= b {
            guard let here = fr.pt(side), i < windowed.count else { continue }
            var xs: [Double] = [], ys: [Double] = []
            for (j, g) in f.enumerated() where abs(times[j] - fr.time) <= half {
                if let q = g.pt(side) { xs.append(Double(q.x)); ys.append(Double(q.y)) }
            }
            guard xs.count >= 5 else { continue }
            let mx = median(xs), my = median(ys)
            // How far this frame sits from the middle of its own window, and
            // how far the window's points spread, both in torso lengths.
            let off = hypot(Double(here.x) - mx, Double(here.y) - my) / torso
            var spread: [Double] = []
            for k in 0..<xs.count { spread.append(hypot(xs[k] - mx, ys[k] - my) / torso) }
            print(String(format: "   %.2fs  windowed speed %5.2f   spread about median %5.3f  %@",
                         fr.time, windowed[i], median(spread),
                         median(spread) < 0.08 ? "ANCHORED" : ""))
            _ = off
        }
    }
}
