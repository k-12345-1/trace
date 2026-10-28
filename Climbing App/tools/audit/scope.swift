import Foundation

/// The bent-arm message names an angle and a moment. They come from different
/// places: the angle is the average over every still frame of the whole climb,
/// the moment is the worst window. This measures how far apart they are.
enum Scope {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── bent arms: the angle said, against the angle in the window pointed at ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let climbing = MetricsEngine.ascent(raw)
            let m = MetricsEngine.compute(frames: raw)
            guard let w = FindingEngine.worstStaticElbowWindow(frames: climbing) else {
                print(String(format: "  %-11@ whole-climb %.0f, no worst window", name,
                             m.staticElbowAngle))
                continue
            }
            let inWindow = climbing.filter { $0.time >= w.start && $0.time <= w.end }
            let local = MetricsEngine.staticElbow(frames: inWindow, times: inWindow.map(\.time))
            print(String(format: "  %-11@ says %.0f degrees, points at %.2f-%.2fs, where it is %.0f  (gap %.0f)",
                         name, m.staticElbowAngle, w.start, w.end, local,
                         abs(m.staticElbowAngle - local)))
        }
    }
}
