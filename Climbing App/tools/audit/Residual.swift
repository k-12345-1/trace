import Foundation
import CoreGraphics

/// Which of a stance's constraints are not met, and by how much.
///
/// The settle solves five things at once and the tests only say which one
/// broke. This says how far each is out, per stance, so the fight between
/// them can be watched rather than guessed at from a red suite.
enum Residual {
    static func run(_ args: [String]) {
        let shape = BetaEngine.Shape(heightOverSpan: 1.0)
        let cases: [(String, Int, Double, Double, Int)] = [
            ("tight, even, 12 holds",     12, 0.075, 0.2, 0),
            ("ordinary, 12 holds",        12, 0.095, 0.4, 0),
            ("reachy, 10 holds",          10, 0.125, 0.4, 0),
            ("long, 18 holds",            18, 0.065, 0.4, 2),
        ]
        let names = ["shoulders below hands", "elbow fold", "knee fold",
                     "foot below hips", "foot within leg", "smear above mat"]
        print("layout                        constraint              stances out   worst (spans)")
        for (name, n, gap, jitter, skips) in cases {
            var out = [Int](repeating: 0, count: 6)
            var worst = [Double](repeating: 0, count: 6)
            var total = 0
            for seed in 0..<40 {
                let rects = LadderRate.wall(n: n, gap: gap, jitter: jitter, skips: skips,
                                            seed: UInt64(seed) &+ 1)
                guard let line = LineEngine.read(holds: rects),
                      let seq = BetaEngine.read(line: line, shape: shape) else { continue }
                let span = seq.span
                let floorY = 1.0
                for p in seq.stances {
                    total += 1
                    func note(_ i: Int, _ by: Double) {
                        if by > 1e-6 { out[i] += 1; worst[i] = max(worst[i], by / span) }
                    }
                    // 1: a hang has the shoulders under the hands.
                    let ceiling = min(p.leftHand.y, p.rightHand.y) - shape.arm * span * BetaEngine.standingLift
                    note(0, ceiling - p.leftShoulder.y)
                    // 2, 3: joints inside a real fold.
                    func angle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double {
                        let v1x = Double(a.x - b.x), v1y = Double(a.y - b.y)
                        let v2x = Double(c.x - b.x), v2y = Double(c.y - b.y)
                        let m1 = (v1x * v1x + v1y * v1y).squareRoot()
                        let m2 = (v2x * v2x + v2y * v2y).squareRoot()
                        guard m1 > 0, m2 > 0 else { return 180 }
                        let cosine: Double = max(-1, min(1, (v1x * v2x + v1y * v2y) / (m1 * m2)))
                        return Foundation.acos(cosine) * 180 / Double.pi
                    }
                    let el = min(angle(p.leftShoulder, p.leftElbow, p.leftHand),
                                 angle(p.rightShoulder, p.rightElbow, p.rightHand))
                    note(1, (BetaEngine.elbowShut - el) / 100)
                    let kn = min(angle(p.leftHip, p.leftKnee, p.leftFoot),
                                 angle(p.rightHip, p.rightKnee, p.rightFoot))
                    note(2, (BetaEngine.kneeShut - kn) / 100)
                    // 4, 5: a planted foot sits below the hips, within a leg.
                    for (foot, hip, on) in [(p.leftFoot, p.leftHip, p.leftFootOnHold),
                                            (p.rightFoot, p.rightHip, p.rightFootOnHold)] where on {
                        note(3, p.hips.y + BetaEngine.highestFoot * span - foot.y)
                        note(4, hypot(foot.x - hip.x, foot.y - hip.y) - shape.leg * span)
                    }
                    // 6: a smear stays off the mat.
                    for (foot, on) in [(p.leftFoot, p.leftFootOnHold), (p.rightFoot, p.rightFootOnHold)]
                    where !on { note(5, foot.y - floorY) }
                }
            }
            for i in 0..<6 {
                guard out[i] > 0 || i == 0 else { continue }
                print(String(format: "%-28@  %-22@  %4d/%-4d     %.3f",
                             i == 0 ? name : "", names[i], out[i], total, worst[i]))
            }
        }
    }
}
