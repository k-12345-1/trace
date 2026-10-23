import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// A foot put down twice, against a foot that never moved.
@Suite("Counting foot adjustments")
struct FootAdjustTests {

    /// A climber still on the wall, with one ankle that lifts and lands again
    /// `by` torso lengths away, halfway through.
    private func clip(moving by: Double) -> [PoseFrame] {
        let torso = 0.20
        return (0..<90).map { i in
            let t = Double(i) / 30
            // The lift: out of the plant window for a few frames, then back.
            let lifting = (42...48).contains(i)
            let after = i > 48
            let x = 0.50 + (after ? by * torso : 0)
            let y = 0.80 - (lifting ? 0.05 : 0)
            let joints: [JointID: Joint] = [
                .leftShoulder: Joint(x: 0.47, y: 0.40, confidence: 0.9),
                .rightShoulder: Joint(x: 0.53, y: 0.40, confidence: 0.9),
                .leftHip: Joint(x: 0.47, y: 0.60, confidence: 0.9),
                .rightHip: Joint(x: 0.53, y: 0.60, confidence: 0.9),
                .leftKnee: Joint(x: 0.47, y: 0.70, confidence: 0.9),
                .rightKnee: Joint(x: 0.53, y: 0.70, confidence: 0.9),
                .leftAnkle: Joint(x: x, y: y, confidence: 0.9),
                .rightAnkle: Joint(x: 0.60, y: 0.80, confidence: 0.9)
            ]
            return PoseFrame(time: t, joints: joints,
                             com: CGPoint(x: 0.50, y: 0.58), meanConfidence: 0.9)
        }
    }

    /// A real shuffle: the foot lands somewhere else on the same hold.
    @Test func aFootPutDownAgainElsewhereCounts() {
        let times = MetricsEngine.footAdjustmentTimes(frames: clip(moving: 0.4))
        #expect(times.count == 1, "\(times)")
    }

    /// The defect: the foot lifts and lands exactly where it was. The tracker
    /// loses the plant for a few frames, and that was being reported to the
    /// climber as imprecision.
    @Test func aFootThatLandsWhereItWasDoesNotCount() {
        #expect(MetricsEngine.footAdjustmentTimes(frames: clip(moving: 0.0)).isEmpty)
        #expect(MetricsEngine.footAdjustmentTimes(frames: clip(moving: 0.05)).isEmpty)
    }

    /// And a hop to a different hold is still not an adjustment.
    @Test func aMoveToANewHoldDoesNotCount() {
        #expect(MetricsEngine.footAdjustmentTimes(frames: clip(moving: 2.0)).isEmpty)
    }

    /// The line sits where the plant radius does, so the two cannot drift
    /// apart: inside that distance is one spot by definition.
    @Test func theLineIsTheSameSpot() {
        // The shortest hop that counts is the distance that defines one spot,
        // which is now the settle radius rather than the plant radius: those
        // split when the fixtures were re-tracked at the rate the app really
        // runs at, because "is this foot bearing weight" and "did this foot
        // stay put for a while" stopped wanting the same number.
        #expect(MetricsEngine.footAdjustLeast == MetricsEngine.footSettleRadius)
        #expect(MetricsEngine.footSettleRadius > MetricsEngine.footPlantRadius)
    }
}
