import Foundation

/// How much of a "while you were still" window the climber was actually
/// still for.
///
/// `bestWindow` builds its window out of the frames that scored, and a frame
/// only scores if it passed the stillness test. The window it reports is the
/// time between the first and last of those, so a window can be 1.1 seconds
/// wide and contain a handful of still frames scattered through a second of
/// movement. The sentence says "while you were still, for 1.1 seconds".
enum Density {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── inside each bent-arms window, how still was the climber ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let w = FindingEngine.worstStaticElbowWindow(frames: f) else {
                print("  \(name): no window"); continue
            }
            let times = f.map(\.time)
            // Both measures: the engine's frame-to-frame one, and the
            // windowed one that `pauses` uses against the same bar.
            let sharp = MetricsEngine.speedSeries(path: f.compactMap(\.com), times: times)
            let speeds = MetricsEngine.windowedSpeed(path: f.compactMap(\.com), times: times,
                                                     half: MetricsEngine.stillWindow)
            var sharpStill = 0
            let still = MetricsEngine.stillSpeed(of: f)
            var inside = 0, stillCount = 0, longestRun = 0.0, runStart: Double?
            for i in f.indices where times[i] >= w.start && times[i] <= w.end {
                inside += 1
                if i < sharp.count, sharp[i] < still { sharpStill += 1 }
                if i < speeds.count, speeds[i] < still {
                    stillCount += 1
                    if runStart == nil { runStart = times[i] }
                } else if let r = runStart {
                    longestRun = max(longestRun, times[i] - r); runStart = nil
                }
            }
            if let r = runStart { longestRun = max(longestRun, w.end - r) }
            print(String(format: """
                  %-11@ window %5.2f-%5.2fs (%.2fs)  windowed-still %2.0f%% (run %.2fs)  \
                frame-to-frame-still %2.0f%%
                """, name, w.start, w.end, w.end - w.start,
                100 * Double(stillCount) / Double(max(inside, 1)), longestRun,
                100 * Double(sharpStill) / Double(max(inside, 1))))
        }
    }
}
