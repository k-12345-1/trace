import Foundation

/// The reported angle over any window, rigidity filter and all, so a window
/// the detector chose can be compared with one it did not.
enum WinCheck {
    static func run(_ name: String, _ spans: [(Double, Double)]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let climbing = MetricsEngine.ascent(raw)
        let lengths = MetricsEngine.limbLengths(climbing.filter { $0.com != nil })
        // The same stillness the detector uses.
        let usable = climbing.filter { $0.com != nil }
        let speeds = MetricsEngine.speedSeries(path: usable.compactMap { $0.com },
                                               times: usable.map(\.time))
        let still = MetricsEngine.stillSpeed(of: usable)
        var speedAt: [Double: Double] = [:]
        for (i, f) in usable.enumerated() where i < speeds.count { speedAt[f.time] = speeds[i] }
        for (a, b) in spans {
            let inside = climbing.filter { $0.time >= a && $0.time <= b }
            let all = inside.compactMap { MetricsEngine.holdingElbow($0, lengths: lengths) }
            let stillRigid = inside.filter { (speedAt[$0.time] ?? .infinity) < still }
                .compactMap { MetricsEngine.holdingElbow($0, lengths: lengths) }
            func say(_ xs: [Double]) -> String {
                xs.isEmpty ? "-" : String(format: "%.0f", xs.reduce(0, +) / Double(xs.count))
            }
            print(String(format: "  %@ %.2f-%.2fs: rigid %d/%d at %@ deg;  still AND rigid %d at %@ deg",
                         name, a, b, all.count, inside.count, say(all),
                         stillRigid.count, say(stillRigid)))
        }
    }
}
