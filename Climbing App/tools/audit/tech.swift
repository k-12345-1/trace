import Foundation
import CoreGraphics

/// Nine of the fourteen findings have never been seen to fire. For each of the
/// ones that depend on a share or a duration, how close does a real climb get
/// to the line? A threshold a real climb never approaches is a finding that
/// will never be shown, and a threshold a real climb sits on top of is one
/// that will fire on everybody.
enum Tech {
    static func run(_ clips: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── the coaches' list against the clips ──")
        print(String(format: "  %-11@ %-22@ %-22@ %-20@ %-20@ %@",
                     "clip", "over-reaching >=0.50", "square hips >=0.40",
                     "high step >=0.30", "hips behind >=0.50", "flared >=1.5s / lock-off"))
        for name in clips {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let climbing = MetricsEngine.ascent(frames)
            let t = TechniqueEngine.read(frames: climbing)
            func show(_ v: Double?, _ n: Int, _ of: Int) -> String {
                guard let v else { return String(format: "%-22@", "not read") }
                return String(format: "%.2f (%d of %d)        ", v, n, of)
            }
            print(String(format: "      steps found %d (high %d), reaches %d, hips judged for lead %d, flares %d, lock-offs %d",
                         t.steps.count, t.highSteps.count, t.upwardReaches.count,
                         t.hipsJudgedForLead, t.flares.count, t.lockOffs.count))
            print(String(format: "  %-11@ %@ %@ %@ %@ %.1fs / %@",
                         name,
                         show(t.feetStayedShare, t.feetStayed.count, t.upwardReaches.count),
                         show(t.squareShare, t.squareAndBent.count, t.hipJudged),
                         show(t.highStepShare, 0, 0),
                         show(t.hipsBehindShare, 0, 0),
                         t.flaredSeconds,
                         t.longestLockOff.map { String(format: "%.1fs", $0.duration) } ?? "none"))
        }
    }
}
