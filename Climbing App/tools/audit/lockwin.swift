import Foundation
import CoreGraphics

/// Which lock-off windows the two stillness definitions disagree about.
///
/// `TechniqueEngine.stillHand` measures wrist speed frame to frame and
/// compares it against `ReachEngine.settleSpeed`, a bar ReachEngine
/// calibrated against net displacement over a window and explicitly refuses
/// to apply frame to frame. Swapping it fails ten test cases, so before
/// anybody recalibrates anything, the windows the two readings disagree
/// about have to be named so they can be filmed and judged by eye.
///
/// Prints every bent-and-still run past half a second under each reading,
/// with the clip, the arm and the time, so `HOLDVIEW` can be pointed at it.
enum LockWin {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── lock-off runs, frame-to-frame stillness against windowed ──")
        print(String(format: "   bar is %.1fs held; anything past 0.5s is listed",
                     TechniqueEngine.lockOffHeld))
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            let times = f.map(\.time)
            print("\n  \(name)   \(f.count) frames, \(String(format: "%.1f", times.last ?? 0))s")
            for (label, sh, el, wr) in [("left ", JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                        ("right", JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                let bent = f.indices.map { i -> Bool in
                    guard let s = f[i].pt(sh), let e = f[i].pt(el), let w = f[i].pt(wr) else { return false }
                    let a = MetricsEngine.angle(at: e, from: s, to: w)
                    return a >= MetricsEngine.plausibleElbow && a < TechniqueEngine.lockOffAngle
                }
                let perFrame = TechniqueEngine.handStillnessForTesting(wr, in: f, torso: torso)
                let windowed = windowSpeeds(wr, f, times, torso).map { $0 < ReachEngine.settleSpeed }
                for (reading, still) in [("frame", perFrame), ("window", windowed)] {
                    for r in runs(bent, still, times) where r.1 >= 0.5 {
                        print(String(format: "    %@ %@  %5.2fs for %.2fs%@",
                                     label, reading, r.0, r.1,
                                     r.1 >= TechniqueEngine.lockOffHeld ? "   REPORTABLE" : ""))
                    }
                }
            }
        }
    }

    /// Contiguous runs of bent-and-still, as the test measures them.
    private static func runs(_ bent: [Bool], _ still: [Bool],
                             _ times: [Double]) -> [(Double, Double)] {
        var out: [(Double, Double)] = [], start: Double?
        for i in times.indices {
            let on = bent[i] && i < still.count && still[i]
            if on { if start == nil { start = times[i] } }
            else if let s = start { out.append((s, times[i] - s)); start = nil }
        }
        if let s = start, let last = times.last { out.append((s, last - s)) }
        return out
    }

    /// ReachEngine's own measure: net displacement across the window over the
    /// window, which is what `settleSpeed` was set against. Reproduced here
    /// rather than reached for, because it is private and the app is clean.
    private static func windowSpeeds(_ joint: JointID, _ frames: [PoseFrame],
                                     _ times: [Double], _ torso: Double) -> [Double] {
        let seen: [(i: Int, t: Double, p: CGPoint)] = frames.indices.compactMap {
            guard let p = frames[$0].pt(joint) else { return nil }
            return ($0, times[$0], p)
        }
        var out = [Double](repeating: 0, count: frames.count)
        guard seen.count > 1 else { return out }
        for k in seen.indices {
            var a = k, b = k
            while a > 0, seen[k].t - seen[a].t < ReachEngine.speedWindow { a -= 1 }
            while b < seen.count - 1, seen[b].t - seen[k].t < ReachEngine.speedWindow { b += 1 }
            guard b > a else { continue }
            let dt = max(seen[b].t - seen[a].t, 0.0005)
            out[seen[k].i] = hypot(Double(seen[a].p.x - seen[b].p.x),
                                   Double(seen[a].p.y - seen[b].p.y)) / dt / torso
        }
        return out
    }
}
