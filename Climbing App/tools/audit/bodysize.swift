import Foundation
import CoreGraphics

/// How big the climber is in frame, and how plausible their limbs are, on
/// every clip. Joint coordinates are normalised, so a torso of 0.12 means the
/// climber's trunk is a eighth of the frame's height.
enum BodySize {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip        torso  tracking  trustworthy  staticElbow  rigid-kept")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw)
            let m = MetricsEngine.compute(frames: raw)
            let torso = MetricsEngine.medianTorso(f) ?? 0
            let r = Rigid.staticElbow(f, grow: 1.15, shrink: 0.45)
            print(String(format: "%-10@  %.3f   %.2f      %@          %3.0f        %d of %d",
                         name, torso, m.trackingConfidence,
                         m.isTrustworthy ? "yes" : "no ", m.staticElbowAngle,
                         r.kept, r.kept + r.dropped))
        }
    }
}
