import Foundation
import CoreGraphics

/// A limb is rigid. Its length in the picture can shrink when it points at the
/// camera, and it can never grow. So the longest it is ever seen is the best
/// estimate of its true length, and a frame where it reads longer than that is
/// a frame where the tracker put a joint somewhere it is not.
enum Rigid {
    static func lengths(_ frames: [PoseFrame], _ a: JointID, _ b: JointID) -> [Double?] {
        frames.map { f in
            guard let p = f.pt(a), let q = f.pt(b) else { return nil }
            return hypot(p.x - q.x, p.y - q.y)
        }
    }
    static func percentile(_ xs: [Double], _ p: Double) -> Double {
        let s = xs.sorted()
        guard !s.isEmpty else { return 0 }
        return s[min(s.count - 1, max(0, Int(Double(s.count - 1) * p)))]
    }

    static func report(_ name: String, _ frames: [PoseFrame]) {
        print("  --- \(name): rigid-limb audit")
        for (side, sh, el, wr) in [("L", JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                   ("R", JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
            let up = lengths(frames, sh, el).compactMap { $0 }
            let fo = lengths(frames, el, wr).compactMap { $0 }
            guard !up.isEmpty, !fo.isEmpty else { continue }
            let upTrue = percentile(up, 0.90), foTrue = percentile(fo, 0.90)
            let upOver = up.filter { $0 > upTrue * 1.15 }.count
            let foOver = fo.filter { $0 > foTrue * 1.15 }.count
            print(String(format: "   %@ upper n=%d p90=%.4f max=%.4f  impossible=%d (%.0f%%)",
                         side, up.count, upTrue, up.max()!, upOver, 100 * Double(upOver) / Double(up.count)))
            print(String(format: "   %@ fore  n=%d p90=%.4f max=%.4f  impossible=%d (%.0f%%)",
                         side, fo.count, foTrue, fo.max()!, foOver, 100 * Double(foOver) / Double(fo.count)))
        }
    }

    /// What `staticElbow` would say if a frame's arm had to be rigid.
    static func staticElbow(_ all: [PoseFrame], grow: Double, shrink: Double) -> (angle: Double, kept: Int, dropped: Int) {
        let frames = all.filter { $0.com != nil }
        let speeds = MetricsEngine.speedSeries(path: frames.compactMap { $0.com }, times: frames.map(\.time))
        let still = MetricsEngine.stillSpeed(of: frames)
        var trueLen: [JointID: Double] = [:]
        for (a, b) in [(JointID.leftShoulder, JointID.leftElbow), (JointID.leftElbow, JointID.leftWrist),
                       (JointID.rightShoulder, JointID.rightElbow), (JointID.rightElbow, JointID.rightWrist)] {
            trueLen[b] = percentile(lengths(frames, a, b).compactMap { $0 }, 0.90)
        }
        var angles: [Double] = []
        var kept = 0, dropped = 0
        for (i, f) in frames.enumerated() {
            guard i < speeds.count, speeds[i] < still else { continue }
            var arms: [Double] = []
            for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                 (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                guard let s = f.pt(sh), let e = f.pt(el), let w = f.pt(wr) else { continue }
                let u = hypot(s.x - e.x, s.y - e.y), fo = hypot(e.x - w.x, e.y - w.y)
                guard let ut = trueLen[el], let ft = trueLen[wr], ut > 0, ft > 0 else { continue }
                let ok = u <= ut * grow && u >= ut * shrink && fo <= ft * grow && fo >= ft * shrink
                if !ok { dropped += 1; continue }
                let a = MetricsEngine.angle(at: e, from: s, to: w)
                if a >= MetricsEngine.plausibleElbow { arms.append(a); kept += 1 }
            }
            if let holding = arms.max() { angles.append(holding) }
        }
        guard !angles.isEmpty else { return (180, kept, dropped) }
        return (angles.reduce(0, +) / Double(angles.count), kept, dropped)
    }
}
