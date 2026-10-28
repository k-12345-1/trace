import Foundation
import CoreGraphics

/// A deadpoint offset is measured from when the hand stopped. If the hand was
/// on the hold well before it stopped, the offset is measuring a settle and
/// the sentence says "arrived", so this prints the speed either side of a
/// contact to see which it is.
enum WristSpeed {
    static func run(_ spec: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":").map(String.init)
        let name = p[0]
        let a = Double(p[1]) ?? 0, b = Double(p[2]) ?? 1
        let side: JointID = p.count > 3 && p[3] == "R" ? .rightWrist : .leftWrist
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 }
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let times = f.map(\.time)
        let sharp = ReachEngine.jointSpeeds(of: side, in: f, times: times, torso: torso)
        let windowed = ReachEngine.windowedJointSpeeds(of: side, in: f, times: times, torso: torso)
        print(String(format: "\n── %@ %@ wrist, settleSpeed %.2f torsos/s ──", name,
                     side == .leftWrist ? "left" : "right", ReachEngine.settleSpeed))
        for (i, fr) in f.enumerated() where fr.time >= a && fr.time <= b {
            guard i < sharp.count, i < windowed.count else { continue }
            print(String(format: "   %.2fs  frame-to-frame %5.2f   windowed %5.2f  %@",
                         fr.time, sharp[i], windowed[i],
                         windowed[i] < ReachEngine.settleSpeed ? "settled" : ""))
        }
    }
}
