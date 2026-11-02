import Foundation

/// The bent-arms sentence, built only from frames where both arms were seen.
///
/// A frame with one readable arm says "at least this straight", because the
/// arm that is missing may be the straighter one and `holdingElbow` returns
/// the straighter of what it can see. Requiring both arms of the climb-wide
/// mean was refused by the footage: it gives katie0674 138 degrees where its
/// own window shows 114 and 53, so it selects different moments rather than
/// cleaner ones.
///
/// The window and the quoted angle are a different matter. Those are a claim
/// about one named stretch of one clip, and a stretch a climber is sent to
/// watch should be one the measurement could actually see. This builds the
/// finding both ways and prints what each would say.
enum ArmFix {
    static func armsSeen(_ f: PoseFrame, _ lengths: [JointID: Double]) -> Int {
        var n = 0
        for side in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                     (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
            guard let s = f.pt(side.0), let e = f.pt(side.1), let w = f.pt(side.2),
                  MetricsEngine.armIsRigid(f, shoulder: side.0, elbow: side.1,
                                           wrist: side.2, lengths: lengths) else { continue }
            if MetricsEngine.angle(at: e, from: s, to: w) >= MetricsEngine.plausibleElbow { n += 1 }
        }
        return n
    }

    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let square = ProcessInfo.processInfo.environment["SQ"] != nil
        print(square ? "with x and y in one unit\n" : "as shipped\n")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            if square { raw = Squared.squared(raw, by: 2160.0 / 3840.0) }
            let m = MetricsEngine.compute(frames: raw)
            guard m.isTrustworthy else { print("\(name): not trustworthy\n"); continue }
            let usable = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard usable.count > 2 else { continue }
            let speeds = MetricsEngine.windowedSpeed(path: usable.compactMap { $0.com },
                                                     times: usable.map(\.time),
                                                     half: MetricsEngine.stillWindow)
            guard speeds.count == usable.count else { continue }
            var at: [Double: Double] = [:]
            for (i, f) in usable.enumerated() { at[f.time] = speeds[i] }
            let still = MetricsEngine.stillSpeed(of: usable)
            let lengths = MetricsEngine.limbLengths(usable)

            func report(_ needBoth: Bool) -> String {
                let w = FindingEngine.bestWindow(frames: usable) { f in
                    guard let s = at[f.time], s < still else { return nil }
                    if needBoth && armsSeen(f, lengths) < 2 { return nil }
                    guard let h = MetricsEngine.holdingElbow(f, lengths: lengths) else { return nil }
                    return 180 - h
                }
                guard let w else { return "no window, so no finding" }
                var angles: [Double] = []
                for f in usable where f.time >= w.start && f.time <= w.end {
                    guard let s = at[f.time], s < still else { continue }
                    if needBoth && armsSeen(f, lengths) < 2 { continue }
                    if let h = MetricsEngine.holdingElbow(f, lengths: lengths) { angles.append(h) }
                }
                guard !angles.isEmpty else { return "no usable frames in the window" }
                let local = angles.reduce(0, +) / Double(angles.count)
                // How much of the window the measurement could actually see.
                // A window whose frames all have one arm missing is a claim
                // about an arm, dressed as a claim about a climber.
                var seen = 0, total = 0
                for f in usable where f.time >= w.start && f.time <= w.end {
                    guard let sp = at[f.time], sp < still,
                          MetricsEngine.holdingElbow(f, lengths: lengths) != nil else { continue }
                    total += 1
                    if armsSeen(f, lengths) == 2 { seen += 1 }
                }
                // The arm the gate threw away, measured anyway. It is not a
                // reading, it is a question: if the arm Trace discarded looks
                // far straighter than the one it kept, the climber may have
                // been hanging off it and the sentence is about the wrong arm.
                var other: [Double] = []
                for f in usable where f.time >= w.start && f.time <= w.end {
                    guard let sp = at[f.time], sp < still,
                          let kept = MetricsEngine.holdingElbow(f, lengths: lengths) else { continue }
                    for side in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                 (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                        guard let a = f.joints[side.0], let b = f.joints[side.1],
                              let c = f.joints[side.2] else { continue }
                        let ang = MetricsEngine.angle(at: b.point, from: a.point, to: c.point)
                        if abs(ang - kept) > 0.5 { other.append(ang) }
                    }
                }
                let om = other.isEmpty ? Double.nan
                    : other.reduce(0, +) / Double(other.count)
                return String(format: "%.2f-%.2fs, about %.0f deg, %d frames, both arms %d%%, discarded arm %@",
                              w.start, w.end, local, angles.count,
                              total > 0 ? Int((100.0 * Double(seen) / Double(total)).rounded()) : 0,
                              other.isEmpty ? "none" : String(format: "%.0f deg (%+.0f)", om, om - local))
            }
            print(String(format: "%@  climb-wide %.0f, the finding %@",
                         name, m.staticElbowAngle,
                         m.staticElbowAngle < FindingEngine.bentArmsBelow ? "fires" : "stays silent"))
            print("   any arm seen:   \(report(false))")
            print("   both arms seen: \(report(true))\n")
        }
    }
}
