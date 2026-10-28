import Foundation
import CoreGraphics

/// Elbow angles, body speed and hips-over-feet across a window, without the
/// video. POSEWIN=clip:from:to
enum PoseWin {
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
        let speeds = MetricsEngine.windowedSpeed(path: f.compactMap(\.com), times: times,
                                                 half: MetricsEngine.stillWindow)
        let still = MetricsEngine.stillSpeed(torso: torso)
        print("\n── \(name) \(a)-\(b)s ──")
        print(String(format: "   still is under %.4f; torso %.4f", still, torso))
        print("    t      com speed  still?  Lelb  Relb   hips off feet (torsos)")
        for i in f.indices where times[i] >= a && times[i] <= b {
            guard i % 6 == 0 else { continue }
            let le = ang(f[i], .leftShoulder, .leftElbow, .leftWrist)
            let re = ang(f[i], .rightShoulder, .rightElbow, .rightWrist)
            var off = "-"
            if let lh = f[i].pt(.leftHip), let rh = f[i].pt(.rightHip),
               let la = f[i].pt(.leftAnkle), let ra = f[i].pt(.rightAnkle) {
                let hip = (Double(lh.x) + Double(rh.x)) / 2
                let foot = (Double(la.x) + Double(ra.x)) / 2
                off = String(format: "%+.2f", (hip - foot) / torso)
            }
            print(String(format: "  %5.2f   %8.4f   %@   %5@ %5@   %@",
                         times[i], speeds[i], speeds[i] < still ? "yes" : "no ",
                         le.map { String(format: "%.0f", $0) } ?? "-",
                         re.map { String(format: "%.0f", $0) } ?? "-", off))
        }
    }
    static func ang(_ f: PoseFrame, _ s: JointID, _ e: JointID, _ w: JointID) -> Double? {
        guard let a = f.pt(s), let b = f.pt(e), let c = f.pt(w) else { return nil }
        return MetricsEngine.angle(at: b, from: a, to: c)
    }
}
