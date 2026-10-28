import Foundation
import CoreGraphics

/// The feet finding divides foot repositionings by hand reaches. Those two
/// numbers are counted from different joints, and a joint that tracks worse
/// contributes fewer events, so the rate can be a statement about the tracker.
enum Rate {
    static func run(_ clips: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── foot repositionings per hand reach, and what each is counted from ──")
        for name in clips {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let climbing = MetricsEngine.ascent(frames)
            let m = MetricsEngine.compute(frames: frames)
            guard m.isTrustworthy else { print("  \(name): not trustworthy"); continue }
            let reaches = ReachEngine.read(frames: climbing)?.reaches.count
            func seen(_ ids: [JointID]) -> Double {
                let n = climbing.filter { f in ids.contains { f.pt($0) != nil } }.count
                return Double(n) / Double(max(1, climbing.count))
            }
            let ankles = seen([.leftAnkle, .rightAnkle])
            let wrists = seen([.leftWrist, .rightWrist])
            let units = reaches.map(Double.init) ?? (m.duration / 3.0)
            let perMove = Double(m.footAdjustments) / max(units, 1)
            let sev = perMove >= 1.6 ? "COSTLY" : perMove >= 1.0 ? "MODERATE" : "minor"
            print(String(format: "  %-11@ %d adjustments / %@ reaches = %.2f per move -> %@   ankles seen in %.0f%% of frames, wrists in %.0f%%",
                         name, m.footAdjustments,
                         reaches.map(String.init) ?? "no", perMove, sev, ankles * 100, wrists * 100))
            // What the rate would be if reaches were counted over the same
            // frames the ankles were.
            if let r = reaches, wrists > 0.01 {
                let scaled = Double(r) * (ankles / wrists)
                print(String(format: "      reaches scaled to the ankles' coverage: %.1f -> %.2f per move (%@)",
                             scaled, Double(m.footAdjustments) / max(scaled, 1),
                             Double(m.footAdjustments) / max(scaled, 1) >= 1.6 ? "COSTLY"
                             : Double(m.footAdjustments) / max(scaled, 1) >= 1.0 ? "MODERATE" : "minor"))
            }
        }
    }
}
