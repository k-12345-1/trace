import Foundation
import CoreGraphics

/// The plant radius against the footage.
///
/// Seven repositionings on katie0676 were pulled out of the clip and looked at
/// one by one: every one is a foot settling, lifting and settling somewhere
/// else. That is ground truth. At the rate the app actually tracks, the
/// detector finds one of them.
enum Sweep {
    static let truth: [Double] = [3.31, 3.50, 6.41, 12.42, 13.02, 13.82, 15.72]

    static func run(_ name: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let f = MetricsEngine.ascent(frames)
        guard let torso = MetricsEngine.medianTorso(f) else { return }

        // How much a tracked ankle moves between neighbouring frames, which is
        // the floor any radius has to clear.
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let pts: [(Double, CGPoint)] = f.compactMap {
                guard let p = $0.pt(ankle) else { return nil }
                return ($0.time, p)
            }
            guard pts.count > 2 else { continue }
            var steps: [Double] = []
            for i in 1..<pts.count {
                steps.append(hypot(pts[i].1.x - pts[i-1].1.x, pts[i].1.y - pts[i-1].1.y) / torso)
            }
            let s = steps.sorted()
            // Over a plant window, the wander is roughly the step times the
            // number of frames in it, if the noise walks rather than cancels.
            print(String(format: "  %@ per-frame step: p50 %.4f p90 %.4f p99 %.4f torso; %.0f frames in a plant window",
                         ankle == .leftAnkle ? "left " : "right",
                         s[s.count/2], s[s.count*9/10], s[s.count*99/100],
                         MetricsEngine.footPlantWindow * 2 * Double(pts.count)
                            / max(0.001, pts.last!.0 - pts.first!.0)))
        }

        print("  radius  placements  repositionings  of the seven seen on the clip")
        for r in [0.12, 0.16, 0.20, 0.25, 0.30, 0.35] {
            var places = 0
            for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
                places += MetricsEngine.placementsForTesting(of: ankle, in: f, torso: torso, radius: r).count
            }
            let times = MetricsEngine.footAdjustmentTimesForTesting(frames: f, radius: r)
            let hit = truth.filter { t in times.contains { abs($0 - t) < 0.6 } }.count
            print(String(format: "  %.2f    %3d         %3d             %d of 7",
                         r, places, times.count, hit))
        }
    }
}
