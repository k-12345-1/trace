import Foundation
import CoreGraphics

/// How far the hips sit sideways of the planted feet while the climber is
/// still, in hip widths. This is what "weight hanging off your arms" is built
/// on, and it fires only on realclimb, whose footage does not exist. The
/// reading itself can still be checked wherever it is largest on a clip that
/// can be looked at.
enum Hips {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── hips outside the feet, in hip widths ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var fr = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            fr = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(fr)))
            let f = MetricsEngine.ascent(fr).filter { $0.com != nil }
            let resting = MetricsEngine.comOffsetFromFeet(frames: f, times: f.map(\.time))
            let instant = MetricsEngine.lateralOffsets(frames: f)
            // The worst single moment, and when.
            var peak = 0.0, at = 0.0
            for (i, v) in instant.enumerated() {
                guard let v, i < f.count else { continue }
                if abs(v) > abs(peak) { peak = v; at = f[i].time }
            }
            let readable = instant.compactMap { $0 }.count
            print(String(format: "  %-11@ resting %.2f, worst single moment %+.2f at %.2fs, readable in %d of %d frames",
                         name, resting, peak, at, readable, f.count))
        }
    }
}
