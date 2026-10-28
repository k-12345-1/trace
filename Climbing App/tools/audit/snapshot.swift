import Foundation

/// Everything a climber is shown for each fixture, as one line per item, so a
/// change to any of it is visible rather than something to notice later.
enum Snapshot {
    static func lines(_ names: [String]) -> [String] {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var out: [String] = []
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            guard m.isTrustworthy else { out.append("\(name) | declined"); continue }
            let climbing = MetricsEngine.ascent(raw)
            let findings = FindingEngine.findings(from: m, frames: climbing)
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: findings, frames: raw)
            let grade = EfficiencyEngine.read(climb)?.grade.label ?? "none"
            out.append("\(name) | \(grade)")
            for f in findings {
                out.append(String(format: "%@ | %@ | %@ | %.1f-%.1fs | %@", name,
                                  f.severity.label, f.kind.title, f.start, f.end, f.message))
            }
        }
        return out
    }

    static func run(_ names: [String]) {
        for l in lines(names) { print(l) }
    }
}
