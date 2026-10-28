import Foundation
import CoreGraphics

/// What the reposition-versus-new-hold line does to the counted total, which
/// is the number a climber is shown.
enum FootBar {
    static func count(_ frames: [PoseFrame], bar: Double) -> [Double] {
        guard let torso = MetricsEngine.medianTorso(frames), torso > 0.01 else { return [] }
        var out: [Double] = []
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let ps = MetricsEngine.placements(of: ankle, in: frames, torso: torso)
            guard ps.count > 1 else { continue }
            var anchor: CGPoint?
            for k in 1..<ps.count {
                let from = ps[k-1], to = ps[k]
                let moved = hypot(to.at.x - from.at.x, to.at.y - from.at.y) / torso
                let gap = to.start - from.end
                guard moved >= MetricsEngine.footAdjustLeast, moved < bar,
                      gap < MetricsEngine.footAdjustSeconds else { continue }
                if let a = anchor, hypot(a.x - to.at.x, a.y - to.at.y) / torso < bar { continue }
                out.append(to.start)
                anchor = to.at
            }
        }
        return out.sorted()
    }

    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── counted repositionings against the new-hold line ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let frames = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            print("  \(name)")
            for bar in [0.45, 0.55, 0.65, 0.9] {
                let ts = count(frames, bar: bar)
                print(String(format: "      %.2f: %d at %@", bar, ts.count,
                             ts.map { String(format: "%.2f", $0) }.joined(separator: ", ")))
            }
        }
    }
}
