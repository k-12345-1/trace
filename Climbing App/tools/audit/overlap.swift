import Foundation
import CoreGraphics

/// Round trips and between moves both report a percentage "of your travel".
/// Whether those two numbers can be compared depends on whether they are
/// measuring the same travel twice, and that had never been checked.
enum Overlap {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── is round-trip travel also counted as between-moves travel? ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            guard let waste = WasteEngine.read(frames: MetricsEngine.ascent(raw)),
                  let moves = MoveEngine.read(frames: tracked), !waste.excursions.isEmpty
            else { continue }
            print(String(format: "  %@  round trips %.0f%% of travel, between moves %.0f%%",
                         name, waste.share * 100, moves.waste * 100))
            for e in waste.excursions {
                // Which counted moves overlap this excursion in time, and how
                // much of their detour falls inside it.
                var inside = 0.0, detour = 0.0
                for m in moves.moves {
                    detour += m.waste
                    let lo = max(m.start, e.start), hi = min(m.end, e.end)
                    if hi > lo { inside += m.waste * (hi - lo) / max(m.end - m.start, 0.001) }
                }
                print(String(format: "      excursion %.2f-%.2fs: %.0f%% of all the between-moves detour lies inside it",
                             e.start, e.end, detour > 0 ? inside / detour * 100 : 0))
            }
        }
    }
}
