import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// An arm is rigid, and a frame where it is not is a tracking failure.
///
/// Measured on five clips of real climbing, between one and eight per cent of
/// the still-frame arm readings have a forearm projecting half as long again
/// as that same forearm ever manages. They were being averaged into the
/// bent-arm reading along with the good ones.
@Suite("Rigid limbs")
struct RigidLimbTests {

    /// A still climber hanging on a straight arm, with one frame in the middle
    /// where the tracker throws the wrist somewhere a wrist cannot be.
    private func clip(breakingAt bad: Int?) -> [PoseFrame] {
        (0..<40).map { i in
            let t = Double(i) / 30
            var joints: [JointID: Joint] = [
                .leftShoulder: Joint(x: 0.50, y: 0.40, confidence: 0.9),
                .rightShoulder: Joint(x: 0.58, y: 0.40, confidence: 0.9),
                .leftHip: Joint(x: 0.51, y: 0.60, confidence: 0.9),
                .rightHip: Joint(x: 0.57, y: 0.60, confidence: 0.9),
                .leftKnee: Joint(x: 0.51, y: 0.75, confidence: 0.9),
                .rightKnee: Joint(x: 0.57, y: 0.75, confidence: 0.9),
                .leftAnkle: Joint(x: 0.51, y: 0.90, confidence: 0.9),
                .rightAnkle: Joint(x: 0.57, y: 0.90, confidence: 0.9),
                // Both arms straight up: shoulder, elbow, wrist in a line.
                .leftElbow: Joint(x: 0.50, y: 0.30, confidence: 0.9),
                .leftWrist: Joint(x: 0.50, y: 0.20, confidence: 0.9),
                .rightElbow: Joint(x: 0.58, y: 0.30, confidence: 0.9),
                .rightWrist: Joint(x: 0.58, y: 0.20, confidence: 0.9)
            ]
            if i == bad {
                // A forearm four times its own length, folded back: the shape
                // of a real tracking failure, and it reads as a bent arm.
                joints[.leftWrist] = Joint(x: 0.90, y: 0.33, confidence: 0.9)
                joints[.rightWrist] = Joint(x: 0.98, y: 0.33, confidence: 0.9)
            }
            return PoseFrame(time: t, joints: joints,
                             com: CGPoint(x: 0.54, y: 0.55), meanConfidence: 0.9)
        }
    }

    @Test func anImpossibleForearmIsNotAnArm() {
        let frames = clip(breakingAt: nil)
        let lengths = MetricsEngine.limbLengths(frames)
        #expect(MetricsEngine.armIsRigid(frames[10], shoulder: .leftShoulder, elbow: .leftElbow,
                                         wrist: .leftWrist, lengths: lengths))

        let broken = clip(breakingAt: 20)
        let brokenLengths = MetricsEngine.limbLengths(broken)
        #expect(!MetricsEngine.armIsRigid(broken[20], shoulder: .leftShoulder, elbow: .leftElbow,
                                          wrist: .leftWrist, lengths: brokenLengths))
        // And the good frames either side of it still count.
        #expect(MetricsEngine.armIsRigid(broken[19], shoulder: .leftShoulder, elbow: .leftElbow,
                                         wrist: .leftWrist, lengths: brokenLengths))
    }

    /// The point of it: one thrown wrist must not become a bent-arm reading.
    @Test func oneThrownWristDoesNotBendTheArms() {
        let clean = MetricsEngine.staticElbow(frames: clip(breakingAt: nil),
                                              times: clip(breakingAt: nil).map(\.time))
        let broken = MetricsEngine.staticElbow(frames: clip(breakingAt: 20),
                                               times: clip(breakingAt: 20).map(\.time))
        #expect(clean > 170, "\(clean)")
        #expect(abs(broken - clean) < 6, "a thrown wrist moved the reading from \(clean) to \(broken)")
    }

    /// A limb's estimate is the longest it is seen, so it never reads as
    /// impossible on a clip where it is simply held out straight throughout.
    @Test func aStraightArmIsNeverImpossible() {
        let frames = clip(breakingAt: nil)
        let lengths = MetricsEngine.limbLengths(frames)
        for f in frames {
            #expect(MetricsEngine.armIsRigid(f, shoulder: .rightShoulder, elbow: .rightElbow,
                                             wrist: .rightWrist, lengths: lengths))
        }
    }
}
