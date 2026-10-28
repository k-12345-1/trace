import Foundation

/// The number the decline copy quotes at a climber, per clip.
enum Conf {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── tracking confidence, the figure the decline sentence prints ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            print(String(format: "  %-11@ tracking %3.0f%%   %@", name,
                         m.trackingConfidence * 100,
                         m.trackingConfidence < 0.6 ? "declined" : "rated"))
        }
    }
}
