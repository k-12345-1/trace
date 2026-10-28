import Foundation

/// The numbers behind the foot cue, without needing the video. For a clip
/// whose footage is not in the repo this is as far as checking can go, and
/// what it buys is comparison: the same quantity on clips that were filmed.
enum StepNum {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── every step, and how far below the hips it landed ──")
        print(String(format: "   high means at or above %.2f torsos below the hips",
                     TechniqueEngine.highStepNearHips))
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            let r = TechniqueEngine.read(frames: f)
            print("  \(name): \(r.steps.count) steps, \(r.highSteps.count) called high")
            for s in r.steps {
                print(String(format: "     %5.2fs  belowHips %@  beforeThrow %@  %@",
                             s.time,
                             s.belowHips.map { String(format: "%+.2f", $0) } ?? "  -  ",
                             s.beforeThrow ? "yes" : "no ",
                             s.isHigh ? "HIGH" : "ordinary"))
            }
        }
    }
}
