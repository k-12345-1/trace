import Foundation
import CoreGraphics

/// Does the body keep its own lengths from stance to stance?
///
/// A climber's bones do not change length, so every drawn segment should be
/// the same in every stance of a route: upper arm, forearm, thigh, shin,
/// torso. `stance()` places the shoulders under the hands at a fixed drop and
/// lets the arm reach whatever the holds demand, so when two holds sit
/// further apart than the arms span the arm is simply drawn longer. This
/// prints, per layout, the shortest and longest each segment is ever drawn
/// and the ratio between them. Anything but 1.00 is a body that changes size
/// as it climbs.
enum BoneLength {
    static func seg(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }

    static func run(_ args: [String]) {
        let shape = BetaEngine.Shape(heightOverSpan: 1.0)
        let cases: [(String, Int, Double, Double, Int)] = [
            ("tight, even, 12 holds",     12, 0.075, 0.2, 0),
            ("ordinary, 12 holds",        12, 0.095, 0.4, 0),
            ("ordinary, 2 big moves",     12, 0.095, 0.4, 2),
            ("reachy, 10 holds",          10, 0.125, 0.4, 0),
            ("reachy, 3 big moves",       10, 0.125, 0.5, 3),
            ("long, 18 holds",            18, 0.065, 0.4, 2),
        ]
        let names = ["upper arm", "forearm", "thigh", "shin", "torso"]
        print("layout                        segment      shortest  longest   longest/shortest")
        var worstOverall = 1.0
        for (name, n, gap, jitter, skips) in cases {
            var worst = [Double](repeating: 1.0, count: 5)
            var at = [(Double, Double)](repeating: (0, 0), count: 5)
            for seed in 0..<40 {
                let rects = LadderRate.wall(n: n, gap: gap, jitter: jitter, skips: skips,
                                            seed: UInt64(seed) &+ 1)
                guard let line = LineEngine.read(holds: rects),
                      let seq = BetaEngine.read(line: line, shape: shape),
                      seq.stances.count > 1 else { continue }
                var lo = [Double](repeating: .infinity, count: 5)
                var hi = [Double](repeating: 0, count: 5)
                // The stances, and the frames between them. A move is
                // mostly the in-between: if a bone only keeps its length at
                // the stances, the limb still shrinks and grows as the
                // climber moves, which is what a viewer actually watches.
                var poses = seq.stances
                if ProcessInfo.processInfo.environment["BONES"] == "move" {
                    poses = stride(from: 0.0, through: 1.0, by: 0.02).compactMap { seq.pose(at: $0) }
                }
                for s in poses {
                    let v = [
                        max(seg(s.leftShoulder, s.leftElbow), seg(s.rightShoulder, s.rightElbow)),
                        max(seg(s.leftElbow, s.leftHand), seg(s.rightElbow, s.rightHand)),
                        max(seg(s.leftHip, s.leftKnee), seg(s.rightHip, s.rightKnee)),
                        max(seg(s.leftKnee, s.leftFoot), seg(s.rightKnee, s.rightFoot)),
                        seg(CGPoint(x: (s.leftShoulder.x + s.rightShoulder.x) / 2,
                                    y: (s.leftShoulder.y + s.rightShoulder.y) / 2), s.hips),
                    ]
                    for i in 0..<5 { lo[i] = min(lo[i], v[i]); hi[i] = max(hi[i], v[i]) }
                }
                for i in 0..<5 where lo[i] > 1e-9 {
                    let r = hi[i] / lo[i]
                    if r > worst[i] { worst[i] = r; at[i] = (lo[i], hi[i]) }
                }
            }
            for i in 0..<5 {
                worstOverall = max(worstOverall, worst[i])
                print(String(format: "%-28@  %-11@  %7.4f  %7.4f   %.2fx%@",
                             i == 0 ? name : "", names[i], at[i].0, at[i].1, worst[i],
                             worst[i] > 1.02 ? "   <-- changes size" : ""))
            }
        }
        print(String(format: "\nworst segment ratio anywhere: %.2fx", worstOverall))
    }
}
