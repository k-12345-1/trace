import Foundation
import CoreGraphics

/// How far the hand is from where it ends up, frame by frame, around a
/// landing. The point is to choose the rule for "it had arrived" off the
/// shape of the data rather than by picking a number.
/// ARRIVE=clip:hand:from:to   hand is l or r
enum Arrive {
    static func run(_ spec: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":")
        let name = String(p[0]), hand: JointID = p[1] == "l" ? .leftWrist : .rightWrist
        let a = Double(p[2]) ?? 0, b = Double(p[3]) ?? 1
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw)
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let times = f.map(\.time)
        let sharp = ReachEngine.jointSpeeds(of: hand, in: f, times: times, torso: torso)
        let win = ReachEngine.windowedJointSpeeds(of: hand, in: f, times: times, torso: torso)
        // Where it ends up: the position at the end of the printed window.
        guard let last = f.last(where: { $0.time <= b })?.pt(hand) else { return }
        print("\n── \(name) \(p[1]) wrist \(a)-\(b)s: distance from where it ends up ──")
        print("    t      dist(torsos)  sharp  windowed")
        for i in f.indices where times[i] >= a && times[i] <= b {
            guard let q = f[i].pt(hand) else { continue }
            print(String(format: "  %5.2f   %6.3f      %5.2f  %5.2f",
                         times[i], MetricsEngine.distance(q, last) / torso,
                         i < sharp.count ? sharp[i] : -1, i < win.count ? win[i] : -1))
        }
    }
}
