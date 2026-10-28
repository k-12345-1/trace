import Foundation

/// The card draws each component's bar from its cost and names the largest by
/// its contribution, which is cost times weight. Where those disagree the
/// page says one thing and draws another.
enum Bars {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── what the bars show against what the sentence names ──")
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
            guard let eff = EfficiencyEngine.read(climb), let worst = eff.worst else { continue }
            let longestBar = eff.components.max { $0.cost < $1.cost }
            let shown = worst.contribution > 0.02
            print(String(format: "  %-11@ sentence names %-14@ (cost %.3f)   longest bar is %-14@ (cost %.3f)  %@%@",
                         name, worst.name, worst.cost,
                         longestBar?.name ?? "-", longestBar?.cost ?? 0,
                         shown ? "" : "[sentence hidden] ",
                         (longestBar?.name == worst.name) ? "" : "<-- DISAGREE"))
            for c in eff.components.sorted(by: { $0.cost > $1.cost }).prefix(3) {
                print(String(format: "        %-14@ bar %.4f   contribution %.4f", c.name, c.cost, c.contribution))
            }
        }
    }
}
