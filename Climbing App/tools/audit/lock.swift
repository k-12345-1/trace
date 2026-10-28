import Foundation
import CoreGraphics

/// The lock-off, asked the same way as the flare: not "does it fire" but "how
/// close does a real climb get, and which clause is the one that stops it".
enum Lock {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── is there a held lock-off anywhere in the clips? ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let f = MetricsEngine.ascent(frames).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f) else { continue }
            for (sh, el, wr, side) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist, "left"),
                                       (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist, "right")] {
                let still = TechniqueEngine.handStillnessForTesting(wr, in: f, torso: torso)
                var bentRun: Double?, bentStillRun: Double?
                var longestBent = 0.0, longestBentStill = 0.0
                for (i, fr) in f.enumerated() {
                    var bent = false
                    if let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) {
                        let a = MetricsEngine.angle(at: e, from: s, to: w)
                        bent = a >= MetricsEngine.plausibleElbow && a < TechniqueEngine.lockOffAngle
                    }
                    if bent { if bentRun == nil { bentRun = fr.time } }
                    else if let r = bentRun { longestBent = max(longestBent, fr.time - r); bentRun = nil }
                    let bs = bent && i < still.count && still[i]
                    if bs { if bentStillRun == nil { bentStillRun = fr.time } }
                    else if let r = bentStillRun { longestBentStill = max(longestBentStill, fr.time - r); bentStillRun = nil }
                }
                if let r = bentRun, let l = f.last?.time { longestBent = max(longestBent, l - r) }
                if let r = bentStillRun, let l = f.last?.time { longestBentStill = max(longestBentStill, l - r) }
                print(String(format: "  %-11@ %-5@ longest bent arm %.2fs; bent with the hand still %.2fs (needs %.2fs)",
                             name, side, longestBent, longestBentStill, TechniqueEngine.lockOffHeld))
            }
        }
    }
}
