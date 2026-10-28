import Foundation
import CoreGraphics

/// realclimb's readings cannot be checked against what the climber did,
/// because its video does not exist. The next best thing is to ask whether
/// the data under them is sound at the moments they point at: a reading taken
/// where the tracker was struggling is suspect whatever it says.
enum RCQ {
    static let windows: [(String, Double, Double)] = [
        ("lock-off",          10.90, 14.30),
        ("elbow-out 0.57s",   12.30, 12.87),
        ("bent arms",         20.41, 21.61),
        ("high step",          7.00,  8.90),
        ("weight on arms",     8.00,  9.20),
    ]

    static func run() {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + "realclimb.json")),
              var fr = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        fr = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(fr)))
        let all = MetricsEngine.ascent(fr)
        guard let torso = MetricsEngine.medianTorso(all.filter { $0.com != nil }) else { return }

        // The ruler, over the clip: a body whose apparent size jumps is a body
        // the measurements are wrong about.
        var sizes: [Double] = []
        for f in all {
            guard let ls = f.pt(.leftShoulder), let rs = f.pt(.rightShoulder),
                  let lh = f.pt(.leftHip), let rh = f.pt(.rightHip) else { continue }
            sizes.append(hypot((ls.x + rs.x)/2 - (lh.x + rh.x)/2,
                               (ls.y + rs.y)/2 - (lh.y + rh.y)/2))
        }
        let srt = sizes.sorted()
        print(String(format: "\n realclimb: torso median %.4f, 5th-95th %.4f-%.4f over %d frames",
                     torso, srt[srt.count/20], srt[srt.count*19/20], sizes.count))

        print(" window                 frames  tracked  both arms  both legs  limb lengths off")
        for (name, a, b) in windows {
            let w = all.filter { $0.time >= a && $0.time <= b }
            guard !w.isEmpty else { continue }
            let tracked = w.filter { $0.meanConfidence > 0 && $0.com != nil }.count
            func has(_ ids: [JointID]) -> Int { w.filter { f in ids.allSatisfy { f.pt($0) != nil } }.count }
            let arms = has([.leftShoulder, .leftElbow, .leftWrist, .rightShoulder, .rightElbow, .rightWrist])
            let legs = has([.leftHip, .leftKnee, .leftAnkle, .rightHip, .rightKnee, .rightAnkle])
            // Segments outside what a limb can do, against the clip's own
            // ninetieth percentile for that segment.
            let lengths = MetricsEngine.limbLengths(all)
            var bad = 0, judged = 0
            for f in w {
                for (p, c) in [(JointID.leftShoulder, JointID.leftElbow), (.leftElbow, .leftWrist),
                               (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist)] {
                    guard let a0 = f.pt(p), let b0 = f.pt(c), let want = lengths[c] else { continue }
                    judged += 1
                    let got = hypot(a0.x - b0.x, a0.y - b0.y)
                    if got > want * MetricsEngine.limbMayGrow { bad += 1 }
                }
            }
            print(String(format: "  %-20@  %4d   %4d     %4d       %4d       %d of %d",
                         name, w.count, tracked, arms, legs, bad, judged))
        }
    }
}
