import Foundation
import CoreGraphics

/// Does the apparent size of the climber change over a clip?
///
/// Every spatial measure is in image units divided by one torso length, and
/// that torso is a single median for the whole climb. If the camera zooms, or
/// the climber moves toward or away from a phone that is not square on, the
/// body's apparent size changes and the divisor is right for one moment and
/// wrong for the rest.
enum Scale {
    static func run(_ clips: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── apparent body size over each clip (shoulder to hip, image units) ──")
        for name in clips {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let tracked = MetricsEngine.ascent(frames)
            var series: [(Double, Double)] = []
            for f in tracked {
                guard let ls = f.pt(.leftShoulder), let rs = f.pt(.rightShoulder),
                      let lh = f.pt(.leftHip), let rh = f.pt(.rightHip) else { continue }
                let sh = CGPoint(x: (ls.x + rs.x) / 2, y: (ls.y + rs.y) / 2)
                let hp = CGPoint(x: (lh.x + rh.x) / 2, y: (lh.y + rh.y) / 2)
                series.append((f.time, hypot(sh.x - hp.x, sh.y - hp.y)))
            }
            guard series.count > 10 else { continue }
            let vals = series.map(\.1).sorted()
            let med = vals[vals.count / 2]
            let lo = vals[vals.count / 20], hi = vals[vals.count * 19 / 20]
            // The biggest sustained change: compare the first and last fifths.
            let n = series.count / 5
            let head = series.prefix(n).map(\.1).sorted()[n / 2]
            let tail = series.suffix(n).map(\.1).sorted()[n / 2]
            print(String(format: "  %-11@ median %.4f  5th-95th %.4f-%.4f (%.0f%% spread)  first fifth %.4f -> last fifth %.4f (%+.0f%%)",
                         name, med, lo, hi, (hi - lo) / med * 100, head, tail, (tail - head) / head * 100))
            // Where the sharpest jump is, over a third of a second.
            var worst = 0.0, worstT = 0.0
            let step = max(1, series.count / 40)
            for i in stride(from: 0, to: series.count - step, by: 1) {
                let r = series[i + step].1 / max(1e-6, series[i].1)
                if abs(log(r)) > abs(log(max(1e-6, worst == 0 ? 1 : worst))) { worst = r; worstT = series[i].0 }
            }
            print(String(format: "      sharpest change %.2fx around %.2fs", worst, worstT))
        }
    }
}
