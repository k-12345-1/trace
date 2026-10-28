import Foundation
import CoreGraphics

enum Probe {
    static func angle(_ f: PoseFrame, _ a: JointID, _ b: JointID, _ c: JointID) -> Double? {
        guard let p = f.pt(a), let q = f.pt(b), let r = f.pt(c) else { return nil }
        let u = CGPoint(x: p.x - q.x, y: p.y - q.y), v = CGPoint(x: r.x - q.x, y: r.y - q.y)
        let n = hypot(u.x, u.y) * hypot(v.x, v.y)
        guard n > 0 else { return nil }
        let cosv = max(-1, min(1, (u.x * v.x + u.y * v.y) / n))
        return acos(cosv) * 180 / .pi
    }
    static func len(_ f: PoseFrame, _ a: JointID, _ b: JointID) -> Double? {
        guard let p = f.pt(a), let q = f.pt(b) else { return nil }
        return hypot(p.x - q.x, p.y - q.y)
    }
    static func run(_ frames: [PoseFrame], from t0: Double, to t1: Double) {
        let torso = MetricsEngine.medianTorso(frames) ?? 0.2
        print(String(format: "    torso=%.3f", torso))
        print("    t      Lelb  Relb | Lupper Lfore  Rupper Rfore | confL confR")
        for f in frames where f.time >= t0 && f.time <= t1 {
            let le = angle(f, .leftShoulder, .leftElbow, .leftWrist)
            let re = angle(f, .rightShoulder, .rightElbow, .rightWrist)
            let lu = len(f, .leftShoulder, .leftElbow), lf = len(f, .leftElbow, .leftWrist)
            let ru = len(f, .rightShoulder, .rightElbow), rf = len(f, .rightElbow, .rightWrist)
            func s(_ d: Double?) -> String { d.map { String(format: "%6.1f", $0) } ?? "     -" }
            func r(_ d: Double?) -> String { d.map { String(format: "%6.2f", $0 / torso) } ?? "     -" }
            let cl = (f.joints[.leftElbow]?.confidence ?? 0 + (f.joints[.leftWrist]?.confidence ?? 0)) / 2
            let cr = (f.joints[.rightElbow]?.confidence ?? 0 + (f.joints[.rightWrist]?.confidence ?? 0)) / 2
            print(String(format: "  %5.2f %@ %@ | %@ %@  %@ %@ | %.2f %.2f",
                         f.time, s(le), s(re), r(lu), r(lf), r(ru), r(rf), cl, cr))
        }
    }
}
