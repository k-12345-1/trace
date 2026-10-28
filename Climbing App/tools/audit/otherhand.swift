import Foundation
import CoreGraphics

/// Where is there a window long enough to inject a lock-off into?
///
/// A lock-off needs the other hand to be doing something, so injecting one
/// means finding a stretch where the other hand is really tracked and really
/// moving, and changing only the arm under test. This lists, per clip, the
/// longest runs where a wrist is tracked and above the settle speed.
enum OtherHand {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── runs where a wrist is tracked and moving, longest first ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw)
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            let times = f.map(\.time)
            for w in [JointID.leftWrist, JointID.rightWrist] {
                let sp = ReachEngine.windowedJointSpeeds(of: w, in: f, times: times, torso: torso)
                let moving = f.indices.map { $0 < sp.count && f[$0].pt(w) != nil
                    && sp[$0] >= ReachEngine.settleSpeed }
                let spans = TechniqueEngine.spans(in: f, minimum: 0) { moving[$0] }
                let best = spans.sorted { $0.duration > $1.duration }.prefix(2)
                for b in best where b.duration >= 1.0 {
                    print(String(format: "  %-11@ %@ moving %5.2f-%5.2fs (%.2fs)",
                                 name, w == .leftWrist ? "left " : "right",
                                 b.start, b.end, b.duration))
                }
            }
        }
    }
}
