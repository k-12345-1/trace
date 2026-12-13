import Foundation
import CoreGraphics

/// What the lean actually comes out at, and what it does to the statistic.
///
/// The branch fails on hips-below-top-hand at 1.93 against a band of 0.8 to
/// 1.5. Two different causes would produce that, and they want opposite
/// fixes: either the lean is biting hard and shrinking the denominator, or
/// the lean is barely moving and something else inflated the number. This
/// prints the lean across stances so the next change is aimed.
enum LeanSpread {
    static func run(_ names: [String]) {
        let shape = BetaEngine.Shape(heightOverSpan: 1.0)
        var leans: [Double] = [], ratios: [Double] = [], necks: [Double] = []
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
                let top = Swift.min(p.leftHand.y, p.rightHand.y)
                // The lean, read back out of the drawn torso.
                leans.append(torso / (shape.torso * seq.span))
                ratios.append((p.hips.y - top) / torso)
                necks.append((sh.y - top) / torso)
            }
        }
        func show(_ name: String, _ v: [Double]) {
            guard !v.isEmpty else { print("\(name): none"); return }
            let s = v.sorted()
            print(String(format: "%-26@ min %.2f  p25 %.2f  med %.2f  p75 %.2f  max %.2f",
                         name, s.first!, s[s.count / 4], s[s.count / 2],
                         s[s.count * 3 / 4], s.last!))
        }
        print("\(leans.count) stances")
        show("lean (drawn/true torso)", leans)
        show("hips below top hand", ratios)
        show("shoulders below top hand", necks)
    }
}
