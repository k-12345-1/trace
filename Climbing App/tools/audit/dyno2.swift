import Foundation
import CoreGraphics

/// How far the hand actually travelled into each contact. A hand thrown to a
/// hold crosses a distance; a hand re-settling on the hold it is already on
/// does not, and the two are currently separated only by a floor of a quarter
/// of a torso.
enum Dyno2 {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── every hand settle, how far it came and how fast ──")
        print(String(format: "   the floor is %.2f torsos", ReachEngine.minimumTravel))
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
                let sharp = ReachEngine.jointSpeeds(of: wrist, in: f, times: times, torso: torso)
                for s in ReachEngine.settles(of: wrist, in: f, torso: torso) {
                    guard let o = f[s.from].pt(wrist), let l = f[s.to].pt(wrist) else { continue }
                    let went = hypot(Double(l.x - o.x), Double(l.y - o.y)) / torso
                    let peak = (s.from...s.to).compactMap { $0 < sharp.count ? sharp[$0] : nil }.max() ?? 0
                    let t = times[s.to]
                    let near = apexes.min(by: { abs($0 - t) < abs($1 - t) })
                    let dyn = near.map { abs(t - $0) <= MetricsEngine.deadpointWindow } ?? false
                    print(String(format: "  %-11@ %@ %6.2fs  came %.2f torsos, peak %.1f/s  %@",
                                 name, wrist == .leftWrist ? "L" : "R", t, went, peak,
                                 dyn ? "COUNTED as a dynamic move" : ""))
                }
            }
        }
    }
}
