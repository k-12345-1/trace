import Foundation
import CoreGraphics

/// How often the beta falls back to its ladder, and what the ladder draws.
///
/// `BetaEngine.read` plans a sequence, and when `plan` returns nil it instead
/// pairs the hand holds bottom to top, `hands[i-1]` with `hands[i]`, one
/// stance per consecutive pair. That path never calls `possible()`, so no
/// stance on it is checked against the body's reach: the shoulders are parked
/// under the hands and the drawn arm grows to whatever the two holds demand.
///
/// So the ladder is both of the reported faults at once, a route that steps
/// through consecutive holds and a figure stretched to follow it. This counts
/// how often it is reached, on layouts built to look like gym boulders.
enum LadderRate {
    /// A boulder: `n` hand holds climbing the wall with a given spread, plus
    /// foot chips. `skip` scatters a few holds far enough apart that a body
    /// cannot span consecutive ones, which is what a real set does when two
    /// holds belong to different moves.
    static func wall(n: Int, gap: Double, jitter: Double, skips: Int, seed: UInt64) -> [CGRect] {
        var rng = SplitMix(seed)
        var out: [CGRect] = []
        var y = 0.9
        var x = 0.5
        for i in 0..<n {
            let far = skips > 0 && i % max(1, n / max(skips, 1)) == 0 && i > 0
            y -= gap * (far ? 1.9 : 1.0) * (1 + jitter * (rng.unit() - 0.5))
            x += gap * (rng.unit() - 0.5) * 1.4
            x = min(max(x, 0.12), 0.88)
            let w = 0.045 + 0.03 * rng.unit()
            out.append(CGRect(x: x - w / 2, y: max(y, 0.04) - w / 2, width: w, height: w))
            // a foot chip beside it
            if i % 2 == 0 {
                let fw = 0.022
                out.append(CGRect(x: min(max(x + gap * 0.5 * (rng.unit() - 0.5), 0.05), 0.92),
                                  y: min(max(y + gap * 0.55, 0.04), 0.95), width: fw, height: fw))
            }
        }
        return out
    }

    struct SplitMix { var s: UInt64
        init(_ s: UInt64) { self.s = s }
        mutating func next() -> UInt64 {
            s &+= 0x9E3779B97F4A7C15
            var z = s
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
        mutating func unit() -> Double { Double(next() >> 11) * (1.0 / 9007199254740992.0) }
    }

    static func run(_ args: [String]) {
        let shape = BetaEngine.Shape(heightOverSpan: 1.0)
        print("layout                         walls  planned  ladder   max arm stretch (x)   worst")
        let cases: [(String, Int, Double, Double, Int)] = [
            ("tight, even, 12 holds",          12, 0.075, 0.2, 0),
            ("ordinary, 12 holds",             12, 0.095, 0.4, 0),
            ("ordinary with 2 big moves",      12, 0.095, 0.4, 2),
            ("reachy, 10 holds",               10, 0.125, 0.4, 0),
            ("reachy with 3 big moves",        10, 0.125, 0.5, 3),
            ("long, 18 holds",                 18, 0.065, 0.4, 2),
        ]
        for (name, n, gap, jitter, skips) in cases {
            var planned = 0, ladder = 0, walls = 0
            var stretches: [Double] = []
            var worst = 0.0
            for seed in 0..<40 {
                let rects = wall(n: n, gap: gap, jitter: jitter, skips: skips, seed: UInt64(seed) &+ 1)
                guard let line = LineEngine.read(holds: rects) else { continue }
                walls += 1
                guard let seq = BetaEngine.read(line: line, shape: shape) else { continue }
                if seq.plan != nil { planned += 1 } else { ladder += 1 }
                let arm = shape.arm * seq.span
                for st in seq.stances {
                    let l = hypot(st.leftShoulder.x - st.leftHand.x, st.leftShoulder.y - st.leftHand.y)
                    let r = hypot(st.rightShoulder.x - st.rightHand.x, st.rightShoulder.y - st.rightHand.y)
                    let s = max(l, r) / max(arm, 1e-9)
                    stretches.append(s)
                    worst = max(worst, s)
                }
            }
            let mean = stretches.isEmpty ? 0 : stretches.reduce(0, +) / Double(stretches.count)
            print(String(format: "%-30@ %5d %8d %7d %10.2f mean %13.2f",
                         name, walls, planned, ladder, mean, worst))
        }
    }
}
