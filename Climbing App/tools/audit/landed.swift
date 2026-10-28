import Foundation
import CoreGraphics

/// When did the hand land, defined without reference to speed.
///
/// Speed is late when the tracked point jitters and early when the hand
/// decelerates. The resting place does not move: take where the wrist sits
/// once it is plainly still, then walk back to the first frame within a
/// short distance of it. That is where the hand arrived, however noisy the
/// frames either side were.
enum Landed {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── where the hand landed, by speed and by the resting place ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            let times = f.map(\.time)
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            let apexes = MetricsEngine.verticalApexes(path: f.compactMap { $0.com }, times: times)
            for wrist in [JointID.leftWrist, JointID.rightWrist] {
                for s in ReachEngine.settles(of: wrist, in: f, torso: torso) {
                    let bySpeed = times[s.to]
                    guard let near = apexes.min(by: { abs($0 - bySpeed) < abs($1 - bySpeed) }),
                          abs(bySpeed - near) <= MetricsEngine.deadpointWindow else { continue }
                    // Where it comes to rest: the median of the quarter second
                    // after the speed detector was satisfied.
                    var xs: [Double] = [], ys: [Double] = []
                    for (j, g) in f.enumerated()
                    where times[j] >= bySpeed && times[j] <= bySpeed + 0.25 {
                        if let q = g.pt(wrist) { xs.append(Double(q.x)); ys.append(Double(q.y)) }
                    }
                    guard xs.count >= 5 else { continue }
                    let rx = xs.sorted()[xs.count / 2], ry = ys.sorted()[ys.count / 2]
                    // Walk back while the wrist stays within a tenth of a
                    // torso of that resting place.
                    var k = s.to
                    while k > s.from, let q = f[k - 1].pt(wrist),
                          hypot(Double(q.x) - rx, Double(q.y) - ry) / torso < 0.10 { k -= 1 }
                    let byRest = times[k]
                    print(String(format: "  %@ %@  apex %.2f   speed says %.2f (%+.0fms)   resting place says %.2f (%+.0fms)",
                                 name, wrist == .leftWrist ? "L" : "R", near,
                                 bySpeed, (bySpeed - near) * 1000,
                                 byRest, (byRest - near) * 1000))
                }
            }
        }
    }
}
