import Foundation

/// How often "your arms sat at about N degrees" is one arm.
///
/// `MetricsEngine.holdingElbow` returns the straighter of whichever arms are
/// readable in the frame. When only one is readable it returns that one, and
/// nothing downstream knows the difference: the climb's static elbow, the
/// finding, its severity and the efficiency leak are all built from a number
/// that may be a single arm's angle while the other arm, the one actually
/// holding her, was simply not detected.
///
/// On katie0673 the left arm drops out from 2.86s to 3.66s while she hangs
/// straight-armed from it, and the reading over that stretch is the folded
/// right arm at 52 to 81 degrees. At 3.67s the left arm comes back and the
/// reading jumps to 164.
///
/// This prints, per clip, how many of the samples behind the static elbow saw
/// both arms and how many saw one, and what the number would be if only
/// two-armed samples counted.
enum BothArms {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip         samples   both arms   one arm   as shipped   both-arms only   difference")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            if ProcessInfo.processInfo.environment["SQ"] != nil {
                raw = Squared.squared(raw, by: 2160.0 / 3840.0)
            }
            let frames = raw.filter { $0.com != nil }
            guard frames.count > 2 else { continue }
            let speeds = MetricsEngine.windowedSpeed(path: frames.compactMap { $0.com },
                                                     times: frames.map(\.time),
                                                     half: MetricsEngine.stillWindow)
            let still = MetricsEngine.stillSpeed(of: frames)
            let lengths = MetricsEngine.limbLengths(frames)
            var all: [Double] = [], both: [Double] = []
            for (i, f) in frames.enumerated() {
                guard i < speeds.count, speeds[i] < still else { continue }
                guard let holding = MetricsEngine.holdingElbow(f, lengths: lengths) else { continue }
                all.append(holding)
                var seen = 0
                for side in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                             (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                    guard f.pt(side.0) != nil, f.pt(side.1) != nil, f.pt(side.2) != nil,
                          MetricsEngine.armIsRigid(f, shoulder: side.0, elbow: side.1,
                                                   wrist: side.2, lengths: lengths) else { continue }
                    let a = MetricsEngine.angle(at: f.pt(side.1)!, from: f.pt(side.0)!, to: f.pt(side.2)!)
                    if a >= MetricsEngine.plausibleElbow { seen += 1 }
                }
                if seen == 2 { both.append(holding) }
            }
            guard !all.isEmpty else { print(String(format: "%-11@   none", name)); continue }
            let ma = all.reduce(0, +) / Double(all.count)
            let mb = both.isEmpty ? Double.nan : both.reduce(0, +) / Double(both.count)
            print(String(format: "%-11@  %7d  %10d  %8d  %10.0f  %15@  %@",
                         name, all.count, both.count, all.count - both.count, ma,
                         both.isEmpty ? "none left" : String(format: "%.0f", mb),
                         both.isEmpty ? "" : String(format: "%+.0f deg", mb - ma)))
        }
    }
}
