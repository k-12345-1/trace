import Foundation

/// How much footage the static elbow angle is actually made of.
///
/// `MetricsEngine.staticElbow` averages every frame that passes the stillness
/// test and has a readable elbow, and returns 180 when there are none. There
/// is no floor under it, unlike the hip cue beside it, which wants fifteen
/// planted samples before it will speak. That angle carries a finding with a
/// severity, a graded leak, a strength and a focus target, so this prints
/// what each clip's number is built from: how many frames, how far apart,
/// and how much they disagree.
enum ElbowN {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip         tracked  still+elbow  share   mean   median    sd   spread        seconds  at")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            if ProcessInfo.processInfo.environment["SQ"] != nil {
                raw = Squared.squared(raw, by: 2160.0 / 3840.0)
            }
            let frames = raw.filter { $0.com != nil }
            let speeds = MetricsEngine.windowedSpeed(path: frames.compactMap { $0.com },
                                                     times: frames.map(\.time),
                                                     half: MetricsEngine.stillWindow)
            let still = MetricsEngine.stillSpeed(of: frames)
            let lengths = MetricsEngine.limbLengths(frames)
            var angles: [Double] = []
            var times: [Double] = []
            for (i, frame) in frames.enumerated() {
                guard i < speeds.count, speeds[i] < still else { continue }
                guard let a = MetricsEngine.holdingElbow(frame, lengths: lengths) else { continue }
                angles.append(a); times.append(frame.time)
            }
            guard !angles.isEmpty else {
                print(String(format: "%-11@  %7d  %11d   none, so the metric returns 180", name, frames.count, 0))
                continue
            }
            let mean = angles.reduce(0, +) / Double(angles.count)
            let sorted = angles.sorted()
            let median = sorted[sorted.count / 2]
            let sd = (angles.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(angles.count)).squareRoot()
            let secs = MetricsEngine.staticElbowSeconds(frames: raw)
            let at = times.prefix(5).map { String(format: "%.1f", $0) }.joined(separator: " ")
            if ProcessInfo.processInfo.environment["ELBOWN"] == "all" {
                print("   every sample, time and the straighter arm:")
                for (t, a) in zip(times, angles) {
                    let f = frames.first { abs($0.time - t) < 1e-9 }
                    func arm(_ s: JointID, _ e: JointID, _ w: JointID) -> String {
                        guard let p = f?.pt(s), let q = f?.pt(e), let r = f?.pt(w) else { return "   —" }
                        return String(format: "%4.0f", MetricsEngine.angle(at: q, from: p, to: r))
                    }
                    print(String(format: "     %6.2fs  straighter %4.0f   left %@  right %@", t, a,
                                 arm(.leftShoulder, .leftElbow, .leftWrist),
                                 arm(.rightShoulder, .rightElbow, .rightWrist)))
                }
            }
            print(String(format: "%-11@  %7d  %11d  %5.1f%%  %5.0f  %7.0f  %4.0f  %4.0f-%-4.0f  %7.2fs  %@",
                         name, frames.count, angles.count,
                         100.0 * Double(angles.count) / Double(max(frames.count, 1)),
                         mean, median, sd, sorted.first!, sorted.last!, secs, at))
        }
    }
}
