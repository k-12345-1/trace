import Foundation
import CoreGraphics

/// The exact ladder the failing test uses, and what the planner makes of it.
///
/// The test wants handOrder to cover at least 6 of its 7 holds. On the branch
/// it reports 4. armMayStretch cannot be the cause: it allows 2.4 arms and a
/// rigid body draws about one, so the gate never trips. This prints what the
/// plan actually contains and how far each drawn arm reaches, so the cut can
/// be found rather than guessed at.
enum LadderPlan {
    static func run(_ names: [String]) {
        func hold(_ x: Double, _ y: Double) -> CGRect {
            CGRect(x: x - 0.02, y: y - 0.02, width: 0.04, height: 0.04)
        }
        let holds = [hold(0.45, 0.90), hold(0.55, 0.80), hold(0.45, 0.70),
                     hold(0.55, 0.60), hold(0.45, 0.50), hold(0.55, 0.40),
                     hold(0.45, 0.30)]
        guard let line = LineEngine.read(holds: holds) else { print("no line"); return }
        print("hand holds: \(line.hands.count)  foot holds: \(line.feet.count)")
        guard let seq = BetaEngine.read(line: line) else { print("no sequence"); return }
        print("stances: \(seq.stances.count)")
        if let plan = seq.plan {
            print("plan states: \(plan.states.count)  handOrder: \(plan.handOrder.count)")
        } else {
            print("plan: none")
        }
        let arm = seq.shape.arm * seq.span
        var worst = 0.0
        for (i, s) in seq.stances.enumerated() {
            let l = hypot(s.leftShoulder.x - s.leftHand.x, s.leftShoulder.y - s.leftHand.y) / arm
            let r = hypot(s.rightShoulder.x - s.rightHand.x, s.rightShoulder.y - s.rightHand.y) / arm
            worst = Swift.max(worst, Swift.max(l, r))
            let onHold = s.leftFootOnHold || s.rightFootOnHold
            print(String(format: "  %2d  armL %.2f  armR %.2f  foot on hold %@",
                         i, l, r, onHold ? "yes" : "no"))
        }
        print(String(format: "worst arm %.2f arms (gate allows %.2f)", worst, BetaEngine.armMayStretch))
    }
}
