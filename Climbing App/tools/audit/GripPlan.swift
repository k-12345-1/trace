import Foundation
import CoreGraphics

/// Whether telling Trace what the holds are changes how it climbs.
///
/// Two walls of the same shape. On each, a pair of holds at every height:
/// one straight above the last, one a little off to the side. With nothing
/// said about them the planner takes the near one, as it should. Say the
/// near ones are slopers and the far ones jugs and a climber would start
/// going sideways for the jugs; this says whether Trace does.
enum GripPlan {
    static func run(_ names: [String]) {
        var holds: [CGRect] = []
        let w = 0.055
        for row in 0..<9 {
            let y = 0.9 - Double(row) * 0.1
            holds.append(CGRect(x: 0.45, y: y, width: w, height: w))        // near, straight up
            holds.append(CGRect(x: 0.62, y: y - 0.012, width: w, height: w)) // far, off to one side
        }
        guard let line = LineEngine.read(holds: holds) else { print("no line"); return }
        let shape = BetaEngine.Shape(heightOverSpan: 1.0)
        // The far ones are the jugs, so the measure is how good the holds
        // it chose were on average, not how many it took.
        func quality(of order: [Int]) -> Double {
            guard !order.isEmpty else { return 0 }
            return order.map { line.holds[$0].minX > 0.55 ? 1.0 : 0.35 }.reduce(0, +) / Double(order.count)
        }
        func handsTaken(_ grip: [Double]?) -> (order: [Int], far: Int) {
            guard let p = BetaEngine.plan(line: line, span: 0.30, shape: shape, grip: grip) else {
                return ([], -1)
            }
            let far = p.handOrder.filter { line.holds[$0].minX > 0.55 }.count
            return (p.handOrder, far)
        }
        let plain = handsTaken(nil)
        // Near ones slopers, far ones jugs.
        let told = line.holds.map { $0.minX > 0.55 ? 1.0 : 0.35 }
        let knowing = handsTaken(told)
        print(String(format: "said nothing:        %2d hand holds, %2d jugs, average hold %.2f",
                     plain.order.count, plain.far, quality(of: plain.order)))
        print(String(format: "told which are jugs: %2d hand holds, %2d jugs, average hold %.2f",
                     knowing.order.count, knowing.far, quality(of: knowing.order)))
        print(plain.order == knowing.order
              ? "the plan did not change"
              : "the plan changed: it goes for the better holds")
    }
}
