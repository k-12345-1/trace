import Foundation
import CoreGraphics

/// How far the climber moved during a lock-off the app called held.
///
/// The detector asks that the hand be still, the arm be bent and the other
/// hand be moving. That is a fair description of a lock-off: you hold a
/// bent arm while the other hand goes somewhere. What it never asks is
/// whether the climber stayed put, and the message says they did: "you held
/// a bent arm still on its hold".
///
/// A hand on a hold stays on the hold for the whole of a pull-through, so
/// the hand being still does not separate holding a position from climbing
/// past it. The thing that separates them is whether the body went
/// anywhere, which is what this measures: the centre of mass over each
/// reported span, in torsos, and the height gained.
enum LockMove {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── what the climber did during each reported lock-off ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            let r = TechniqueEngine.read(frames: f)
            guard !r.lockOffs.isEmpty else { print("  \(name): none reported"); continue }
            for s in r.lockOffs {
                let inside = f.filter { $0.time >= s.start && $0.time <= s.end }
                guard let first = inside.first?.com, let last = inside.last?.com,
                      inside.count > 1 else { continue }
                var path = 0.0
                for i in 1..<inside.count {
                    guard let a = inside[i - 1].com, let b = inside[i].com else { continue }
                    path += MetricsEngine.distance(a, b)
                }
                let rise = Double(first.y - last.y) / torso
                print(String(format: """
                      %-11@ %5.2fs for %.2fs: com moved %.2f torsos net, \
                    %.2f along its path, %+.2f torsos of height
                    """, name, s.start, s.duration,
                    MetricsEngine.distance(first, last) / torso, path / torso, rise))
            }
        }
    }
}
