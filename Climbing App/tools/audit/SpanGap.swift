import Foundation
import CoreGraphics

/// How big a climber is against the holds they use, measured off the clips.
///
/// `BetaEngine.spansPerGap` is 2.6: the drawn body's arm span is taken as
/// 2.6 times the route's median gap between hand holds. Nothing in the repo
/// records where 2.6 came from, and it decides how large the figure is drawn,
/// which in turn decides whether the solver has to fold the arms to reach a
/// hold that is already close.
///
/// The clips have no wall scan, but they have the hands. A hand on a hold is
/// a hand that stops, so a run of frames where a wrist stays inside a small
/// radius is a hold, and its position is the mean of that run. The gaps
/// between one hand's successive holds are then the gaps a real climber
/// actually spanned.
///
/// Measured in square units, x scaled into y's, because a distance that mixes
/// the axes is otherwise stretched by the frame's shape.
enum SpanGap {
    /// A wrist is on a hold while it stays inside this share of the climber's
    /// own arm length.
    static let stillRadius = 0.22
    /// And stays there for at least this long.
    static let stillSeconds = 0.30

    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip         arm    span   hand holds   median gap   span/gap")
        var ratios: [Double] = []
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            raw = Squared.squared(raw, by: 2160.0 / 3840.0)
            let frames = raw.filter { $0.meanConfidence > 0 }
            guard frames.count > 10 else { continue }

            // The arm, as the longest shoulder-to-wrist seen: an arm is only
            // that long when it is straight, and it is straight often.
            var arms: [Double] = []
            for f in frames {
                for (s, w) in [(JointID.leftShoulder, JointID.leftWrist),
                               (JointID.rightShoulder, JointID.rightWrist)] {
                    guard let a = f.pt(s), let b = f.pt(w) else { continue }
                    arms.append(hypot(a.x - b.x, a.y - b.y))
                }
            }
            guard !arms.isEmpty else { continue }
            let sorted = arms.sorted()
            // The 95th centile rather than the maximum, which is a tracking
            // spike more often than a straight arm.
            let arm = sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
            var shoulders: [Double] = []
            for f in frames {
                guard let l = f.pt(.leftShoulder), let r = f.pt(.rightShoulder) else { continue }
                shoulders.append(hypot(l.x - r.x, l.y - r.y))
            }
            let shoulder = shoulders.isEmpty ? arm * 0.55
                : shoulders.sorted()[min(shoulders.count - 1, Int(Double(shoulders.count) * 0.9))]
            let span = arm * 2 + shoulder

            // Where each hand stopped.
            var holds: [CGPoint] = []
            for joint in [JointID.leftWrist, JointID.rightWrist] {
                var runStart = 0
                var anchor: CGPoint?
                var run: [CGPoint] = []
                func close() {
                    let secs = run.count >= 2 ? frames[min(runStart + run.count - 1, frames.count - 1)].time
                        - frames[min(runStart, frames.count - 1)].time : 0
                    if secs >= stillSeconds, run.count >= 3 {
                        let mx = run.map(\.x).reduce(0, +) / Double(run.count)
                        let my = run.map(\.y).reduce(0, +) / Double(run.count)
                        holds.append(CGPoint(x: mx, y: my))
                    }
                    run = []; anchor = nil
                }
                for (i, f) in frames.enumerated() {
                    guard let p = f.pt(joint) else { close(); continue }
                    if let a = anchor, hypot(p.x - a.x, p.y - a.y) <= arm * stillRadius {
                        run.append(p)
                    } else {
                        close(); anchor = p; runStart = i; run = [p]
                    }
                }
                close()
            }
            // Gaps between successive distinct holds.
            var gaps: [Double] = []
            for (a, b) in zip(holds, holds.dropFirst()) {
                let d = hypot(a.x - b.x, a.y - b.y)
                if d > arm * 0.15 { gaps.append(d) }
            }
            guard !gaps.isEmpty else {
                print(String(format: "%-11@  %.3f  %.3f  %6d holds   no gaps", name, arm, span, holds.count))
                continue
            }
            let g = gaps.sorted()[gaps.count / 2]
            let ratio = span / g
            ratios.append(ratio)
            print(String(format: "%-11@  %.3f  %.3f  %6d       %.3f        %.2f",
                         name, arm, span, holds.count, g, ratio))
        }
        if !ratios.isEmpty {
            let s = ratios.sorted()
            print(String(format: "\nmedian span/gap across %d clips: %.2f   (range %.2f to %.2f)",
                         s.count, s[s.count / 2], s.first!, s.last!))
            print("BetaEngine.spansPerGap is 2.6")
        }
    }
}
