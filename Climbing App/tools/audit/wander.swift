import Foundation

/// Per move: how far the body went against how far it had to, so the
/// "not toward the next hold" share can be pointed at a moment and watched.
enum Wander {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── between moves, per move ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01,
                  let r = MoveEngine.read(frames: f) else { print("  \(name): no moves"); continue }
            print(String(format: "  %@  %d moves, %.0f%% of travel not toward the next hold",
                         name, r.moves.count, r.waste * 100))
            for m in r.moves.sorted(by: { $0.waste > $1.waste }).prefix(3) {
                print(String(format: "     %5.2f-%5.2fs  travelled %.2f  direct %.2f  detour %.2f torsos",
                             m.start, m.end, m.travelled / torso, m.direct / torso,
                             m.waste / torso))
            }
        }
    }
}
