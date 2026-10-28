import Foundation
import CoreGraphics

/// A finding points at a stretch of a climb and makes a claim about what the
/// body did there. If the joints that claim rests on are missing through half
/// of it, the claim is about frames the tracker was not sure about.
/// `isTrustworthy` gates the whole climb; nothing gates the window.
enum Evid {
    /// What each kind of finding is a reading of.
    static func joints(_ k: LeakKind) -> [JointID] {
        switch k {
        case .bentArms, .lockOffHeld, .elbowsFlared, .mistimedDynamics, .overReaching, .squareHips:
            return [.leftShoulder, .leftElbow, .leftWrist, .rightShoulder, .rightElbow, .rightWrist]
        case .impreciseFeet, .highStep:
            return [.leftHip, .rightHip, .leftKnee, .leftAnkle, .rightKnee, .rightAnkle]
        case .weightOnArms, .hipsBehind:
            return [.leftHip, .rightHip, .leftAnkle, .rightAnkle]
        default:
            return [.leftHip, .rightHip]
        }
    }

    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── how much of each finding's own window has the joints it rests on ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var fr = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            fr = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(fr)))
            let climbing = MetricsEngine.ascent(fr)
            let m = MetricsEngine.compute(frames: fr)
            guard m.isTrustworthy else { continue }
            for f in FindingEngine.findings(from: m, frames: climbing) {
                let w = climbing.filter { $0.time >= f.start && $0.time <= f.end }
                guard !w.isEmpty else { continue }
                let need = joints(f.kind)
                let ok = w.filter { fr in need.allSatisfy { fr.pt($0) != nil } }.count
                print(String(format: "  %-11@ %-28@ %-9@ %3d frames, joints in %3d (%3.0f%%)",
                             name, f.kind.title, f.severity.label, w.count, ok,
                             Double(ok) / Double(w.count) * 100))
            }
        }
    }
}
