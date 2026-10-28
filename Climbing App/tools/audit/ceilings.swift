import Foundation

/// Each part of the cost is divided by a ceiling: the reading at which that
/// measure is as bad as it gets. A ceiling nothing ever approaches is a
/// component that can never carry its weight, so the worst seen is worth
/// re-measuring whenever the measures change. Several changed today.
enum Ceilings {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var worst: [String: (cost: Double, detail: String, clip: String)] = [:]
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
            for c in eff.components {
                if worst[c.name] == nil || c.cost > worst[c.name]!.cost {
                    worst[c.name] = (c.cost, c.detail, name)
                }
            }
        }
        print("\n── how close each part of the cost ever gets to its ceiling ──")
        for (name, w) in worst.sorted(by: { $0.value.cost > $1.value.cost }) {
            print(String(format: "  %-14@ worst %.2f of 1.00 on %-10@  (%@)",
                         name, w.cost, w.clip, w.detail))
        }
    }
}
