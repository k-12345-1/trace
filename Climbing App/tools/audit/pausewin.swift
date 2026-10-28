import Foundation

/// Where the climber was judged to be not moving, so it can be watched.
enum PauseWin {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── the pauses, and what share of the climb they are ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            let p = MetricsEngine.pauses(path: f.compactMap(\.com), times: f.map(\.time), torso: torso)
            let d = (f.last?.time ?? 0) - (f.first?.time ?? 0)
            let still = p.reduce(0.0) { $0 + ($1.end - $1.start) }
            print(String(format: "  %-11@ %.1fs climb, %d pause(s), %.1fs still (%.0f%%)",
                         name, d, p.count, still, 100 * still / max(d, 0.01)))
            for q in p { print(String(format: "     %5.2f-%5.2fs  (%.2fs)", q.start, q.end, q.end - q.start)) }
        }
    }
}
