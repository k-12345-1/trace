import Foundation
import CoreGraphics

/// How many limbs move at once, measured.
///
/// Real climbing keeps three points of contact and moves one limb at a
/// time; that is the first thing any coaching source says about movement,
/// and nothing in the suite checks it. This counts, for every step of
/// every route the scanner finds on the six real walls, how many of the
/// four limbs change position by more than a hold's width.
enum Limbs {
    static func run(_ names: [String]) {
        var hist: [Int: Int] = [:]
        var steps = 0, routes = 0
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
                }
            }
        }
        print("routes \(routes)  steps \(steps)")
        for n in 0...4 {
            let c = hist[n] ?? 0
            print(String(format: "  %d limbs move  %4d  %5.1f%%", n, c,
                         steps > 0 ? Double(c) * 100 / Double(steps) : 0))
        }
    }
}
