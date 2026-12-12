import Foundation
import CoreGraphics

/// How CLOSE a hand gets to its own shoulder, which is the question the
/// earlier probes never asked: they reported the worst arm, 1.00, and said
/// nothing about the other end.
///
/// twoLink draws a nought-degree joint only through its degenerate branch,
/// which needs the two ends within 1e-9 of each other. If no stance comes
/// near that, the collapse story is wrong and the 1.65 degree elbow has
/// another cause.
enum ArmMin {
    static func run(_ names: [String]) {
        let shape = BetaEngine.Shape(heightOverSpan: 1.0)
        var arms: [Double] = [], legs: [Double] = []
        for layout in 0..<4 {
            var holds: [CGRect] = []
            let w = 0.055
            for row in 0..<(8 + layout) {
                let y = 0.9 - Double(row) * (0.085 + Double(layout) * 0.006)
                holds.append(CGRect(x: 0.40 + Double(row % 2) * 0.14, y: y, width: w, height: w))
                holds.append(CGRect(x: 0.58 - Double(row % 2) * 0.12, y: y - 0.02, width: w, height: w))
            }
            guard let line = LineEngine.read(holds: holds),
                  let seq = BetaEngine.read(line: line, shape: shape) else { continue }
            let arm = shape.arm * seq.span, leg = shape.leg * seq.span
            for p in seq.stances {
                arms.append(hypot(p.leftShoulder.x - p.leftHand.x, p.leftShoulder.y - p.leftHand.y) / arm)
                arms.append(hypot(p.rightShoulder.x - p.rightHand.x, p.rightShoulder.y - p.rightHand.y) / arm)
                legs.append(hypot(p.leftHip.x - p.leftFoot.x, p.leftHip.y - p.leftFoot.y) / leg)
                legs.append(hypot(p.rightHip.x - p.rightFoot.x, p.rightHip.y - p.rightFoot.y) / leg)
            }
        }
        // The fold floors, as settle computes them with no foreshortening.
        let u = shape.upperArm, f = shape.forearm
        let armNear = (u * u + f * f - 2 * u * f * cos(BetaEngine.tightestElbow * .pi / 180)).squareRoot() / shape.arm
        let t = shape.thigh, s = shape.shin
        let legNear = (t * t + s * s - 2 * t * s * cos(BetaEngine.tightestKnee * .pi / 180)).squareRoot() / shape.leg
        func show(_ n: String, _ v: [Double], floor: Double) {
            guard !v.isEmpty else { print("\(n): none"); return }
            let x = v.sorted()
            print(String(format: "%-10@ min %.4f  p05 %.3f  med %.3f  max %.3f   floor %.3f  under floor %d of %d",
                         n, x.first!, x[x.count / 20], x[x.count / 2], x.last!, floor,
                         v.filter { $0 < floor - 1e-6 }.count, v.count))
        }
        show("arm", arms, floor: armNear)
        show("leg", legs, floor: legNear)
    }
}
