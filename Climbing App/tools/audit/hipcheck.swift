import Foundation
import CoreGraphics

/// The hip cue on every clip: the reading, the bar it is judged against, and
/// the moment it is worst, so a silence can be watched as well as a claim.
enum HipCheck {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip        comOffset  bar     fires  worst moment")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            let climbing = MetricsEngine.ascent(raw)
            let w = FindingEngine.worstOffsetWindow(frames: climbing)
            let fires = m.comOffsetFromFeet > 0.74
            print(String(format: "%-10@  %6.3f    %.3f   %@    %@",
                         name, m.comOffsetFromFeet, 0.74,
                         fires ? "yes" : "no ",
                         w.map { String(format: "%.2f-%.2fs", $0.start, $0.end) } ?? "none"))
        }
    }
}
