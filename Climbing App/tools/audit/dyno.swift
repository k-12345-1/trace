import Foundation
import CoreGraphics

/// "On 2 of 2 dynamic moves your hand arrived early" names a count, and a
/// count is only checked when every member of it is. One of climb0514's two
/// was filmed. This finds both.
enum Dyno {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── the dynamic moves and when the hand arrived ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            let times = tracked.map(\.time)
            let offsets = MetricsEngine.deadpointOffsets(frames: tracked, times: times)
            guard !offsets.isEmpty else { print("  \(name): no dynamic moves"); continue }
            print(String(format: "  %-11@ %d dynamic move(s), offsets %@", name, offsets.count,
                         offsets.map { String(format: "%+.0fms", $0 * 1000) }.joined(separator: ", ")))
            // Re-walk the engine's own search so each catch can be named and
            // filmed, rather than only counted.
            let path = tracked.compactMap { $0.com }
            let apexes = MetricsEngine.verticalApexes(path: path, times: times)
            for wrist in [JointID.leftWrist, JointID.rightWrist] {
                for contact in MetricsEngine.handContacts(frames: tracked, times: times, joint: wrist) {
                    guard let apex = apexes.min(by: { abs($0 - contact) < abs($1 - contact) }),
                          abs(contact - apex) <= MetricsEngine.deadpointWindow else { continue }
                    print(String(format: "      %@ hand caught at %.2fs, apex %.2fs, %.0fms apart",
                                 wrist == .leftWrist ? "left " : "right", contact, apex,
                                 abs(contact - apex) * 1000))
                }
            }
        }
    }
}
