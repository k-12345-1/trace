import Foundation

/// How many reaches each clip has, which is the denominator the foot rate is
/// judged against. Changing when a hand is deemed to have landed changes
/// which throws qualify, so this is the number to watch.
enum ReachCount {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw)
            let r = ReachEngine.read(frames: f)?.reaches ?? []
            let m = MetricsEngine.compute(frames: f)
            print(String(format: "  %-11@ reaches %2d   footAdjustments %d   rate %.2f per move",
                         name, r.count, m.footAdjustments,
                         r.isEmpty ? -1 : Double(m.footAdjustments) / Double(r.count)))
        }
    }
}
