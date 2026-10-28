import Foundation
import CoreGraphics

/// The flare, re-asked now that a run tolerates a gap in time rather than a
/// gap of three frames. The lock-off was suppressed by exactly that, and the
/// 0.08 seconds measured for the flare earlier was measured with a stricter
/// run rule than the detector now uses.
enum Flare2 {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── flared elbow, with the run tolerance as a duration ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var fr = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            fr = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(fr)))
            let f = MetricsEngine.ascent(fr)
            let t = TechniqueEngine.read(frames: f)
            // The longest run the detector's own span rule finds, with the
            // duration requirement taken off, so a near miss is visible.
            guard let torso = MetricsEngine.medianTorso(f.filter { $0.com != nil }) else { continue }
            let usable = f.filter { $0.com != nil }
            var longest = 0.0
            var at = ""
            for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                 (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                let still = TechniqueEngine.handStillnessForTesting(wr, in: usable, torso: torso)
                let spans = TechniqueEngine.spans(in: usable, minimum: 0) { i in
                    guard i < still.count, still[i],
                          let s = usable[i].pt(sh), let e = usable[i].pt(el), let w = usable[i].pt(wr)
                    else { return false }
                    let a = MetricsEngine.angle(at: e, from: s, to: w)
                    guard a >= MetricsEngine.plausibleElbow, a < TechniqueEngine.flareBentBelow
                    else { return false }
                    return TechniqueEngine.elbowOffLine(shoulder: s, elbow: e, wrist: w) / torso
                        >= TechniqueEngine.flareAbove
                }
                if let best = spans.max(by: { $0.duration < $1.duration }), best.duration > longest {
                    longest = best.duration
                    at = String(format: "%.2f-%.2fs %@", best.start, best.end,
                                sh == .leftShoulder ? "left" : "right")
                }
            }
            print(String(format: "  %-11@ flared %.2fs reported; longest run the span rule finds %.2fs (needs %.2fs)",
                         name, t.flaredSeconds, longest, TechniqueEngine.flareHeld) + "  \(at)")
        }
    }
}
