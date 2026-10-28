import Foundation
import CoreGraphics

/// The longest chicken wing under the most generous reading there is.
///
/// The earlier sweep required unbroken frames, which is the strict reading
/// and so cannot establish that no held instance exists: the detector's own
/// run rule tolerates a gap of `TechniqueEngine.tolerance`, so a position
/// held through a few dropped frames counts as one span to it and as several
/// to a stricter measure.
///
/// This uses the detector's own `spans`, on the geometry alone, with the
/// hand-stillness condition dropped. Nothing the finding could see can be
/// longer than this.
enum FlareSpan2 {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── the longest elbow-out under the most generous reading ──")
        print(String(format: "   the detector's own span rule, gap tolerance %.2fs, stillness dropped",
                     TechniqueEngine.tolerance))
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            var longest = 0.0, at = 0.0, n = 0
            for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                 (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                let got = TechniqueEngine.spans(in: f, minimum: 0) { i in
                    guard let s = f[i].pt(sh), let e = f[i].pt(el), let w = f[i].pt(wr)
                    else { return false }
                    let a = MetricsEngine.angle(at: e, from: s, to: w)
                    guard a >= MetricsEngine.plausibleElbow, a < TechniqueEngine.flareBentBelow
                    else { return false }
                    return TechniqueEngine.elbowOffLine(shoulder: s, elbow: e, wrist: w) / torso
                        >= TechniqueEngine.flareAbove
                }
                n += got.count
                for g in got where g.duration > longest { longest = g.duration; at = g.start }
            }
            print(String(format: "  %-11@ %2d spans, longest %.2fs at %.2fs   needs %.1fs",
                         name, n, longest, at, TechniqueEngine.flareHeld))
        }
    }
}
