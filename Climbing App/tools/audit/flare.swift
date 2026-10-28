import Foundation
import CoreGraphics

/// Flared elbows and lock-offs read zero on every clip. Which clause of each
/// condition is the one that never holds?
enum Flare {
    static func run(_ clips: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── the two findings that measure nothing ──")
        for name in clips {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let f = MetricsEngine.ascent(frames).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }

            var elbowUp = 0, wristDown = 0, both = 0, judged = 0
            var bentAndStill = 0, bentFrames = 0
            var longestBent = 0.0, runStart: Double?
            var aboveMax = -9.9

            for fr in f {
                for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                     (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                    guard let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) else { continue }
                    judged += 1
                    let above = Double(s.y - e.y) / torso
                    aboveMax = max(aboveMax, above)
                    let up = above >= TechniqueEngine.flareAbove
                    let down = w.y >= s.y
                    if up { elbowUp += 1 }
                    if down { wristDown += 1 }
                    if up && down { both += 1 }
                }
                // Lock-off: a bent arm, held.
                var anyBent = false
                for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                     (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                    guard let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) else { continue }
                    let a = MetricsEngine.angle(at: e, from: s, to: w)
                    if a >= MetricsEngine.plausibleElbow && a < TechniqueEngine.lockOffAngle {
                        anyBent = true; bentFrames += 1
                    }
                }
                if anyBent {
                    if runStart == nil { runStart = fr.time }
                } else if let r = runStart {
                    longestBent = max(longestBent, fr.time - r); runStart = nil
                }
            }
            if let r = runStart, let last = f.last?.time { longestBent = max(longestBent, last - r) }
            _ = bentAndStill

            // What "elbows out" looks like from the side: how far the elbow
            // stands off the straight line from shoulder to wrist, upward.
            var offsets: [Double] = []
            for fr in f {
                for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                     (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                    guard let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) else { continue }
                    let dx = w.x - s.x, dy = w.y - s.y
                    let len = max(hypot(dx, dy), 1e-9)
                    // Positive when the elbow is above the line, y growing down.
                    let off = ((e.x - s.x) * dy - (e.y - s.y) * dx) / len
                    offsets.append(Double(off) / torso * (dx >= 0 ? 1 : -1))
                }
            }
            let srt = offsets.sorted()
            func p(_ q: Int) -> Double { srt.isEmpty ? 0 : srt[max(0, min(srt.count - 1, srt.count * q / 100))] }
            print(String(format: "      elbow off the shoulder-wrist line, torso lengths: p10 %.3f  p50 %.3f  p90 %.3f  p98 %.3f  max %.3f",
                         p(10), p(50), p(90), p(98), srt.last ?? 0))
            print(String(format: "  %-11@ flare: elbow above shoulder in %d of %d arm-frames (%.0f%%), wrist below shoulder in %.0f%%, BOTH in %d. Highest the elbow ever got: %.2f torso above the shoulder (needs %.2f)",
                         name, elbowUp, judged, Double(elbowUp) / Double(max(1, judged)) * 100,
                         Double(wristDown) / Double(max(1, judged)) * 100, both,
                         aboveMax, TechniqueEngine.flareAbove))
            print(String(format: "      lock-off: a bent arm in %d of %d frames, longest unbroken stretch %.1fs (needs %.1fs)",
                         bentFrames, f.count, longestBent, TechniqueEngine.lockOffHeld))
        }
    }
}
