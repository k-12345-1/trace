import Foundation

/// The grade a climber sees is the cost put through the cut points and then
/// capped by the findings. The cut point values are the part that cannot be
/// placed without a spread of graded climbs, so it is worth knowing how often
/// they are the thing deciding and how often the findings are.
enum WhoGrades {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── what decides the grade a climber is shown ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            guard m.isTrustworthy else { print("  \(name): declined"); continue }
            let climbing = MetricsEngine.ascent(raw)
            let findings = FindingEngine.findings(from: m, frames: climbing)
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: findings, frames: raw)
            guard let eff = EfficiencyEngine.read(climb) else { continue }
            let fromCost = EfficiencyEngine.grade(for: eff.cost)
            let shown = eff.grade
            // How far the cost is from the nearest cut, as a fraction of the
            // band it sits in: a cost in the middle of a band would need the
            // cut to move a long way to change the grade.
            let cuts = EfficiencyEngine.cuts
            var nearest = Double.infinity
            for c in cuts { nearest = min(nearest, abs(eff.cost - c)) }
            let who = shown == fromCost ? "the cut points" : "a finding, capped down from \(fromCost.label)"
            print(String(format: "  %-11@ cost %.3f -> %-15@ shown %-15@ decided by %@;  nearest cut %.3f away",
                         name, eff.cost, fromCost.label, shown.label, who, nearest))
        }
    }
}
