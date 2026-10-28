import Foundation

/// The round trip bar has been judged against the excursions it keeps and
/// drops. What it does to the word on a climber's screen had not been asked,
/// and that is what they are affected by.
///
/// The engine's own components are taken and the round trip one is replaced
/// with its cost at a different bar, then the cost is recomputed by the
/// engine's rule: per family, the worst one counts.
enum TripGrade {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        func band(_ c: Double) -> String {
            for (i, cut) in EfficiencyEngine.cuts.enumerated() where c < cut {
                return EfficiencyEngine.Grade(rawValue: 5 - i)?.label ?? "?"
            }
            return "Very inefficient"
        }
        print("\n── the grade at different round trip bars ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            guard m.isTrustworthy else { continue }
            let climbing = MetricsEngine.ascent(raw)
            let f = FindingEngine.findings(from: m, frames: climbing)
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: f, frames: raw)
            guard let eff = EfficiencyEngine.read(climb) else { continue }
            var line = String(format: "  %-11@", name)
            for bar in [0.35, 0.40, 0.45, 0.50, 0.55] {
                let share = TripBar.read(climbing, bar: bar)?.share ?? 0
                let cost = min(max(share / EfficiencyEngine.wasteCeiling, 0), 1)
                let parts = eff.components.map { c -> (Double, Double, EfficiencyEngine.Family) in
                    c.name == "Round trips" ? (cost, c.weight, c.family) : (c.cost, c.weight, c.family)
                }
                let byFamily = Dictionary(grouping: parts, by: { $0.2 }).values
                let total = byFamily.reduce(0.0) { $0 + ($1.map { $0.1 }.max() ?? 0) }
                let charged = byFamily.reduce(0.0) { $0 + ($1.map { $0.0 * $0.1 }.max() ?? 0) }
                let c = total > 0 ? charged / total : 0
                line += String(format: "   %.2f: %.0f%% %@", bar, share * 100,
                               String(band(c).prefix(4)))
            }
            print(line)
        }
    }
}
