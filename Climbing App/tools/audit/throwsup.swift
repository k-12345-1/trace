import Foundation

/// `beforeThrow` suppresses a high step on the grounds that a high foot ahead
/// of a dynamic move is where the move comes from rather than a fault. It is
/// a rule that can only hide findings, never produce them, so nothing fails
/// if it is wrong. This asks whether it ever hides one here.
enum ThrowsUp {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── steps that would be called high but for beforeThrow ──")
        var suppressed = 0, highs = 0
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let climbing = MetricsEngine.ascent(raw)
            guard let torso = MetricsEngine.medianTorso(climbing), torso > 0.01 else { continue }
            let steps = TechniqueEngine.steps(in: climbing, torso: torso)
            for s in steps {
                guard let b = s.belowHips else { continue }
                let nearHips = b <= TechniqueEngine.highStepNearHips
                if s.isHigh { highs += 1 }
                if nearHips && s.beforeThrow {
                    suppressed += 1
                    print(String(format: "  %@ %.2fs  landed %.2f torsos below the hips, hidden by a throw",
                                 name, s.time, b))
                }
            }
        }
        print("  \(highs) called high across the set; \(suppressed) hidden by beforeThrow")
    }
}
