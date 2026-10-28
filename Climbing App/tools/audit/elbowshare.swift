import Foundation
import CoreGraphics

/// What the bent-arm component would cost if it were a share of the climb
/// like its four siblings, instead of an angle with no duration in it.
enum ElbowShare {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip        angle  angleCost  stillShare   now     as a share   grade now -> then")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard f.count > 2, m.staticElbowAngle > 0 else { continue }
            let path = f.compactMap { $0.com }, times = f.map(\.time)
            let bar = MetricsEngine.stillSpeed(of: f)
            let win = MetricsEngine.windowedSpeed(path: path, times: times,
                                                  half: MetricsEngine.stillWindow)
            let stillShare = Double(win.filter { $0 < bar }.count) / Double(win.count)

            let ec = EfficiencyEngine.elbowCeiling, ef = EfficiencyEngine.elbowFloor
            let angleCost = min(1, max(0, (ef - m.staticElbowAngle) / (ef - ec)))
            let now = angleCost
            let then = min(1, max(0, angleCost * stillShare / EfficiencyEngine.pauseCeiling))

            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m,
                              findings: FindingEngine.findings(from: m,
                                        frames: MetricsEngine.ascent(raw)), frames: raw)
            guard let eff = EfficiencyEngine.read(climb) else { continue }
            let w = EfficiencyEngine.elbowWeight
            let newCost = eff.cost - now * w + then * w
            func grade(_ c: Double) -> String { EfficiencyEngine.grade(for: c).label }
            print(String(format: "%-10@  %5.0f   %5.2f      %5.0f%%     %.3f   %.3f        %@ -> %@",
                         name, m.staticElbowAngle, angleCost, stillShare * 100,
                         eff.cost, newCost, eff.grade.label, grade(newCost)))
        }
    }
}
