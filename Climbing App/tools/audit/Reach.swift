import Foundation
import CoreGraphics

/// Where the shoulder sits relative to its hand: below it, or beside it.
///
/// tightestElbow keeps the hand about 0.82 of an arm from the shoulder, so
/// that distance has to go somewhere. Spent downwards it is a dead hang and
/// hips-below-top-hand fails; spent sideways the figure stands and reaches.
enum Reach {
    static func run(_ names: [String]) {
        let shape = BetaEngine.Shape(heightOverSpan: 1.0)
        var vert: [Double] = [], horiz: [Double] = []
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
            for p in seq.stances {
                let sh = CGPoint(x: (p.leftShoulder.x + p.rightShoulder.x) / 2,
                                 y: (p.leftShoulder.y + p.rightShoulder.y) / 2)
                let torso = hypot(sh.x - p.hips.x, sh.y - p.hips.y)
                guard torso > 1e-9 else { continue }
                let hand = p.leftHand.y < p.rightHand.y ? p.leftHand : p.rightHand
                vert.append((sh.y - hand.y) / torso)
                horiz.append(abs(sh.x - hand.x) / torso)
            }
        }
        func show(_ n: String, _ v: [Double]) {
            guard !v.isEmpty else { print("\(n): none"); return }
            let s = v.sorted()
            print(String(format: "%-28@ med %.2f  p75 %.2f  max %.2f",
                         n, s[s.count / 2], s[s.count * 3 / 4], s.last!))
        }
        print("\(vert.count) stances")
        show("shoulder BELOW top hand", vert)
        show("shoulder BESIDE top hand", horiz)
    }
}
