import Foundation

/// Eight of the fourteen findings fire on none of the clips. The flare's
/// silence has been explained; the rest have not, and a detector that cannot
/// fire looks exactly like one that correctly never does.
///
/// This prints each silent detector's reading on every clip against the bar
/// it would have to clear.
enum Silent {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        struct Row { let clip: String; let m: Metrics; let t: TechniqueEngine.Reading }
        var rows: [Row] = []
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            guard m.isTrustworthy else { continue }
            rows.append(Row(clip: name, m: m,
                            t: TechniqueEngine.read(frames: MetricsEngine.ascent(raw))))
        }
        func line(_ what: String, _ bar: String, _ f: (Row) -> String) {
            print(String(format: "  %-22@ needs %-18@ %@", what, bar,
                         rows.map { "\($0.clip.suffix(4)) \(f($0))" }.joined(separator: "  ")))
        }
        print("\n── the detectors that never speak, and how near they come ──")
        line("Wandering", "> 0.28") { String(format: "%.2f", $0.m.moveWaste ?? 0) }
        // The real condition, which is a third of the climb spent still
        // across two stops or more. An earlier version of this line divided
        // stops by moves, which is a different detector's arithmetic, and
        // made katie0672 look as though it were above a bar it is nowhere
        // near.
        line("Hesitation", "> 35% still, 2+ stops") {
            String(format: "%.0f%% in %d", $0.m.pauseTotal / max($0.m.duration, 0.01) * 100,
                   $0.m.pauseCount)
        }
        line("Over-reaching", "> 0.50 of reaches") {
            $0.t.feetStayedShare.map { String(format: "%.2f", $0) } ?? "-"
        }
        line("Square hips", "> 0.40 of reaches") {
            $0.t.squareShare.map { String(format: "%.2f", $0) } ?? "-"
        }
        // Printed as a count, because a share of zero and a share of nothing
        // look the same and only one of them is a climber keeping their hips
        // in.
        line("Hips behind", "> 0.50 of reaches") {
            "\($0.t.hipsBehind.count)/\($0.t.hipsJudgedForLead)"
        }
        line("Over-reaching n", "of reaches") {
            "\($0.t.feetStayed.count)/\($0.t.upwardReaches.count)"
        }
        line("Square hips n", "of reaches") {
            "\($0.t.squareAndBent.count)/\($0.t.hipJudged)"
        }
        line("Flared elbow", "> 1.5s held") { String(format: "%.2f", $0.t.flaredSeconds) }
        line("Lurchy", "jerk vs history") { String(format: "%.1f", $0.m.movingJerk ?? 0) }
        line("Unopposed", "bracketed/compression") {
            String(format: "%.2f/%.2f", $0.m.bracketedFraction, $0.m.compressionFraction)
        }
    }
}
