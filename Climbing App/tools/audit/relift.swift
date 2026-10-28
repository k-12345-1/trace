import Foundation
import CoreGraphics

/// "12 percent of your height was gained twice" is a climber-facing number on
/// a clip that can be looked at, and it had never been checked. This finds
/// the descents it is made of so they can be filmed.
enum Relift {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── the height given back, and where ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.01 else { continue }
            let path = tracked.compactMap { $0.com }
            let times = tracked.map(\.time)
            guard let lift = BodyScale.lift(path: path, torso: torso) else {
                print("  \(name): no lift reading"); continue
            }
            print(String(format: "  %-11@ net %.2f torsos, gross %.2f, ratio %.3f -> %d%% gained twice",
                         name, lift.net / torso, lift.gross / torso, lift.ratio,
                         Int(((lift.ratio - 1) * 100).rounded())))
            // The largest drop in height anywhere, regardless of the band, so
            // a zero can be told from a climb that never lost height.
            var peak = path[0].y, worst = 0.0, worstAt = 0.0, worstFrom = 0.0
            var peakAt = times[0]
            for i in 1..<path.count {
                if path[i].y < peak { peak = path[i].y; peakAt = times[i] }
                let drop = path[i].y - peak
                if drop > worst { worst = drop; worstAt = times[i]; worstFrom = peakAt }
            }
            print(String(format: "      largest drop anywhere: %.2f torsos, from %.2fs to %.2fs (band is %.2f)",
                         worst / torso, worstFrom, worstAt, BodyScale.reversalDeadband))
            // Walk the same deadband and name each descent, so the number has
            // moments behind it rather than only a total.
            let band = BodyScale.reversalDeadband * torso
            var extreme = path[0].y, goingUp = true, mark = 0
            for i in 1..<path.count {
                let y = path[i].y
                if goingUp {
                    if y < extreme { extreme = y; mark = i }
                    else if y - extreme > band {
                        print(String(format: "      down from %.2fs, %.2f torsos given back",
                                     times[mark], (y - extreme) / torso))
                        goingUp = false; extreme = y; mark = i
                    }
                } else {
                    if y > extreme { extreme = y; mark = i }
                    else if extreme - y > band {
                        print(String(format: "      back up from %.2fs", times[mark]))
                        goingUp = true; extreme = y; mark = i
                    }
                }
            }
        }
    }
}
