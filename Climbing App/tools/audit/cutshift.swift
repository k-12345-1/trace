import Foundation

/// If the cut points are inherited and unjustified, the question a climber is
/// affected by is how much their label would move if the cuts were somewhere
/// else. This shifts every cut together and counts the labels that change.
enum CutShift {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var costs: [(String, Double, EfficiencyEngine.Grade)] = []
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            guard m.isTrustworthy else { continue }
            let climbing = MetricsEngine.ascent(raw)
            let findings = FindingEngine.findings(from: m, frames: climbing)
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: findings, frames: raw)
            guard let eff = EfficiencyEngine.read(climb) else { continue }
            costs.append((name, eff.cost, eff.grade))
        }
        func gradeWith(_ cuts: [Double], _ cost: Double) -> EfficiencyEngine.Grade {
            for (i, c) in cuts.enumerated() where cost < c {
                return EfficiencyEngine.Grade(rawValue: 5 - i) ?? .mixed
            }
            return .veryInefficient
        }
        print("\n── if every cut moved together, how many labels change ──")
        for shift in [-0.06, -0.04, -0.02, -0.01, 0.01, 0.02, 0.04, 0.06] {
            let moved = EfficiencyEngine.cuts.map { $0 + shift }
            var changed: [String] = []
            for (n, c, g) in costs where gradeWith(moved, c) != g {
                changed.append("\(n) -> \(gradeWith(moved, c).label)")
            }
            print(String(format: "  %+.2f: %d of %d change%@", shift, changed.count, costs.count,
                         changed.isEmpty ? "" : "   " + changed.joined(separator: ", ")))
        }
        // How much of this is just what banding does, rather than a fault.
        let width = 0.15
        print(String(format: "\n   bands are about %.2f wide, so a cost dropped at random lands within",
                     width))
        print(String(format: "   0.025 of a cut about %.0f%% of the time. Three of six is %.0f%%.",
                     0.05 / width * 100, 3.0 / 6 * 100))
    }
}
