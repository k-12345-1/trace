import Foundation
import CoreGraphics

/// How many limbs move at once, and whether a still step is a weight shift.
///
/// Real climbing keeps three points of contact and moves one limb at a
/// time. A step where no limb moves is not automatically wrong: a climber
/// does shift weight over the feet without moving one. So a still step is
/// split by whether the body goes anywhere.
enum Limbs {
    static func run(_ names: [String]) {
        var hist: [Int: Int] = [:]
        var steps = 0, routes = 0, shift = 0, dead = 0
        var shiftBy: [Double] = []
        for name in ["gymwall", "wall2", "wall3", "wall4", "wall5", "wall6"] {
            guard let img = WallOutline.image(name) else { continue }
            for s in RouteScanner.palette(in: img) {
                guard let line = LineEngine.read(holds: s.holds.map { $0.rect }),
                      let seq = BetaEngine.read(line: line), seq.stances.count >= 2 else { continue }
                routes += 1
                let near = seq.span * 0.25
                for i in 1..<seq.stances.count {
                    let a = seq.stances[i - 1], b = seq.stances[i]
                    var moved = 0
                    for (p, q) in [(a.leftHand, b.leftHand), (a.rightHand, b.rightHand),
                                   (a.leftFoot, b.leftFoot), (a.rightFoot, b.rightFoot)] {
                        if hypot(p.x - q.x, p.y - q.y) > near { moved += 1 }
                    }
                    hist[moved, default: 0] += 1
                    steps += 1
                    if moved == 0 {
                        // Did the body go anywhere, if the limbs did not?
                        let d = max(hypot(a.hips.x - b.hips.x, a.hips.y - b.hips.y),
                                    hypot(a.head.x - b.head.x, a.head.y - b.head.y)) / seq.span
                        shiftBy.append(d)
                        if d > 0.02 { shift += 1 } else { dead += 1 }
                    }
                }
            }
        }
        print("routes \(routes)  steps \(steps)")
        for n in 0...4 {
            let c = hist[n] ?? 0
            print(String(format: "  %d limbs move  %4d  %5.1f%%", n, c,
                         steps > 0 ? Double(c) * 100 / Double(steps) : 0))
        }
        print("still steps: \(shift) shift the body, \(dead) go nowhere at all")
        let s = shiftBy.sorted()
        if !s.isEmpty {
            func q(_ f: Double) -> Double { s[min(s.count - 1, max(0, Int(f * Double(s.count))))] }
            print(String(format: "  body movement on a still step, spans: min %.4f med %.4f max %.4f",
                         s.first ?? 0, q(0.5), s.last ?? 0))
        }
    }
}
