import Foundation
import CoreGraphics

/// The ladder the last failing test uses, and whether any stance gets both
/// feet onto holds. The route has seven hand holds and no foot holds, so a
/// foot on a hold means a foot on a hand hold.
enum LadderPlan {
    static func run(_ names: [String]) {
        func hold(_ x: Double, _ y: Double) -> CGRect {
            CGRect(x: x - 0.02, y: y - 0.02, width: 0.04, height: 0.04)
        }
        let holds = [hold(0.45, 0.90), hold(0.55, 0.80), hold(0.45, 0.70),
                     hold(0.55, 0.60), hold(0.45, 0.50), hold(0.55, 0.40),
                     hold(0.45, 0.30)]
        guard let line = LineEngine.read(holds: holds),
              let seq = BetaEngine.read(line: line) else { print("no sequence"); return }
        let leg = seq.shape.leg * seq.span
        let t = seq.shape.thigh, s = seq.shape.shin
        let floor = (t * t + s * s - 2 * t * s * cos(BetaEngine.tightestKnee * .pi / 180)).squareRoot() / seq.shape.leg
        print("stances \(seq.stances.count)  leg floor \(String(format: "%.3f", floor)) of a leg")
        var both = 0
        for (i, p) in seq.stances.enumerated() {
            let lf = hypot(p.leftHip.x - p.leftFoot.x, p.leftHip.y - p.leftFoot.y) / leg
            let rf = hypot(p.rightHip.x - p.rightFoot.x, p.rightHip.y - p.rightFoot.y) / leg
            if p.leftFootOnHold && p.rightFootOnHold { both += 1 }
            print(String(format: "  %2d  L %@ %.3f   R %@ %.3f", i,
                         p.leftFootOnHold ? "hold" : "smear", lf,
                         p.rightFootOnHold ? "hold" : "smear", rf))
        }
        print("stances with both feet on holds: \(both)")
    }
}
