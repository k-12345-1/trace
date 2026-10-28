import Foundation

/// When the climber first reached the top, at several tolerances, against
/// where the ascent is actually cut. The cut decides what every later
/// measurement is allowed to charge for, so a cut that sits seconds past the
/// last climbing move hands the waste and efficiency measures a stretch of
/// hanging to score.
enum Tops {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── where the ascent is cut, against first arrival at the top ──")
        print("   tolerance is torsos below the peak height")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let all = raw.filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(all), torso > 0.01 else { continue }
            let heights = all.map { $0.com!.y }.sorted()
            let peak = heights[min(heights.count - 1,
                                   Int(Double(heights.count) * MetricsEngine.topPercentile))]
            let kept = MetricsEngine.ascent(raw)
            var line = String(format: "  %-11@ cut %5.2fs  clip ends %5.2fs  |",
                              name, kept.last?.time ?? -1, all.last?.time ?? -1)
            for tol in [0.10, 0.20, 0.30, 0.40, 0.50] {
                let first = all.first { ($0.com!.y - peak) / torso <= tol }?.time ?? -1
                line += String(format: "  %.2f:%5.2fs", tol, first)
            }
            print(line)
        }
    }
}
