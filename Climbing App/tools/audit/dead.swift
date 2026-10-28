import Foundation
import CoreGraphics

/// The deadpoint finding says a hand arrived late, catching on the way back
/// down. That is a claim about one moment, and it has never been looked at.
enum Dead {
    static func run(_ name: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var fr = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        fr = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(fr)))
        let f = MetricsEngine.ascent(fr).filter { $0.com != nil }
        let times = f.map(\.time), path = f.compactMap { $0.com }
        let apexes = MetricsEngine.verticalApexes(path: path, times: times)
        let offsets = MetricsEngine.deadpointOffsets(frames: f, times: times)
        print("\n\(name)")
        print("  apexes at: " + apexes.map { String(format: "%.2f", $0) }.joined(separator: ", "))
        print("  offsets (seconds, positive means caught late): "
              + offsets.map { String(format: "%+.3f", $0) }.joined(separator: ", "))
        // The hand contacts, so the claim can be put beside the apex it is
        // measured against.
        for joint in [JointID.leftWrist, JointID.rightWrist] {
            let cs = MetricsEngine.handContacts(frames: f, times: times, joint: joint)
            print("  \(joint == .leftWrist ? "left" : "right") hand lands at: "
                  + cs.map { String(format: "%.2f", $0) }.joined(separator: ", "))
        }
        // The centre of mass height either side of the apex nearest the
        // finding, so "on the way back down" is checkable as a number too.
        for a in apexes {
            print(String(format: "  around the apex at %.2fs (bigger y is lower on the wall):", a))
            for t in stride(from: a - 0.6, through: a + 0.6, by: 0.15) {
                if let i = times.indices.min(by: { abs(times[$0] - t) < abs(times[$1] - t) }) {
                    print(String(format: "    %.2fs  y=%.4f", times[i], path[i].y))
                }
            }
        }
    }
}
