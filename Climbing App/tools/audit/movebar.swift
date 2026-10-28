import Foundation
import CoreGraphics

/// What requiring a move to have gone somewhere, as well as to have
/// travelled, does to the reported detour.
enum MoveBar {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── detour charged, with and without a floor on how far the move went ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            guard let r = MoveEngine.read(frames: tracked),
                  let torso = MetricsEngine.medianTorso(tracked), torso > 0.01 else { continue }
            var line = String(format: "  %-11@ as it is: %d moves, %.0f%%", name,
                              r.moves.count, r.waste * 100)
            for bar in [0.2, 0.35, 0.5] {
                let kept = r.moves.filter { $0.direct / torso >= bar }
                let travelled = kept.reduce(0) { $0 + $1.travelled }
                let direct = kept.reduce(0) { $0 + $1.direct }
                let waste = travelled > 0 ? max(0, travelled - direct) / travelled : 0
                line += String(format: "   |  floor %.2f: %d moves, %.0f%%", bar, kept.count, waste * 100)
            }
            print(line)
        }
    }
}
