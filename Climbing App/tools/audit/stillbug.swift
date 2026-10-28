import Foundation
import CoreGraphics

/// Is the flare silent because nobody holds a chicken wing, or because the
/// stillness test cannot see a still hand?
///
/// `TechniqueEngine.stillHand` compares a frame-to-frame wrist speed against
/// `ReachEngine.settleSpeed`. ReachEngine itself does not do that, and says
/// why in a comment: frame to frame at sixty a second a hand held perfectly
/// still reads at over a torso a second of pure tracker noise, nearly three
/// times the bar. It uses a window instead. This prints both over the
/// geometric chicken wing on katie0676.
enum StillBug {
    static func run(_ spec: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":").map(String.init)
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + p[0] + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let a = Double(p[1]) ?? 0, b = Double(p[2]) ?? 1
        let wrist: JointID = p.count > 3 && p[3] == "R" ? .rightWrist : .leftWrist
        let times = f.map(\.time)
        let frameToFrame = TechniqueEngine.handStillnessForTesting(wrist, in: f, torso: torso)
        let windowed = ReachEngine.windowedJointSpeeds(of: wrist, in: f, times: times, torso: torso)
        var stillByFrame = 0, stillByWindow = 0, n = 0
        for (i, fr) in f.enumerated() where fr.time >= a && fr.time <= b {
            guard i < frameToFrame.count, i < windowed.count else { continue }
            n += 1
            if frameToFrame[i] { stillByFrame += 1 }
            if windowed[i] < ReachEngine.settleSpeed { stillByWindow += 1 }
        }
        print(String(format: "\n  %@ %@ wrist, %.2f-%.2fs, %d frames", p[0],
                     wrist == .leftWrist ? "left" : "right", a, b, n))
        print(String(format: "    still frame to frame : %3d (%.0f%%)  <- what the flare uses",
                     stillByFrame, Double(stillByFrame) / Double(max(n,1)) * 100))
        print(String(format: "    still over a window  : %3d (%.0f%%)  <- what ReachEngine uses",
                     stillByWindow, Double(stillByWindow) / Double(max(n,1)) * 100))
    }
}
