import Foundation

/// How often each wrist is tracked at all. A landing cannot be found in
/// frames where the hand is not there, so this bounds what any amount of
/// tuning to the settle logic could recover.
enum Seen {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── wrist tracking across the ascent ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard !f.isEmpty else { continue }
            var line = String(format: "  %-11@ %4d frames |", name, f.count)
            for (label, j) in [("left", JointID.leftWrist), ("right", .rightWrist)] {
                let seen = f.filter { $0.pt(j) != nil }.count
                // The longest stretch with the wrist missing.
                var worst = 0.0, run: Double?
                for fr in f {
                    if fr.pt(j) == nil { if run == nil { run = fr.time } }
                    else if let r = run { worst = max(worst, fr.time - r); run = nil }
                }
                line += String(format: "  %@ %3.0f%% (longest blind %.2fs)",
                               label, 100 * Double(seen) / Double(f.count), worst)
            }
            print(line)
        }
    }
}
