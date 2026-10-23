import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// Early and late are claims about what the body was doing when the hand
/// landed, and they were being decided by the sign of a subtraction instead.
///
/// `verticalApexes` reports where the rise stops being fast, not where it
/// stops, so a hand can land after it while the climber is still travelling
/// upward. climb0514 was told it caught on the way back down on both of its
/// dynamic moves, and its centre of mass rises through both catches for more
/// than half a second afterwards. Nothing in the suite noticed, because
/// nothing checked the direction against the body.
@Suite("Early and late are read off the body")
struct DeadpointDirectionTests {

    private final class BundleToken {}

    private func body(_ t: Double, _ y: Double, hand hy: Double) -> PoseFrame {
        let j: [JointID: Joint] = [
            .leftShoulder: Joint(x: 0.47, y: y - 0.10, confidence: 0.9),
            .rightShoulder: Joint(x: 0.53, y: y - 0.10, confidence: 0.9),
            .leftElbow: Joint(x: 0.45, y: y - 0.18, confidence: 0.9),
            .rightElbow: Joint(x: 0.55, y: y - 0.18, confidence: 0.9),
            .leftWrist: Joint(x: 0.45, y: hy, confidence: 0.9),
            .rightWrist: Joint(x: 0.55, y: y - 0.20, confidence: 0.9),
            .leftHip: Joint(x: 0.47, y: y, confidence: 0.9),
            .rightHip: Joint(x: 0.53, y: y, confidence: 0.9),
            .leftKnee: Joint(x: 0.47, y: y + 0.10, confidence: 0.9),
            .rightKnee: Joint(x: 0.53, y: y + 0.10, confidence: 0.9),
            .leftAnkle: Joint(x: 0.47, y: y + 0.20, confidence: 0.9),
            .rightAnkle: Joint(x: 0.53, y: y + 0.20, confidence: 0.9)
        ]
        return PoseFrame(time: t, joints: j, com: CGPoint(x: 0.50, y: y), meanConfidence: 0.9)
    }

    /// A throw where the hand lands while the body is still going up, and the
    /// same throw where it lands after the body has turned over. The only
    /// difference is when the hand stops.
    private func throwClip(handStopsAt k: Int) -> ([PoseFrame], [Double]) {
        var frames: [PoseFrame] = []
        // Up fast, then over the top, then back down: a real arc.
        // The hand: holds low, is thrown over six frames, then sits on its
        // hold and does not move again. A teleporting hand is not a throw and
        // the reach detector is right to ignore one.
        let low = 0.62, high = 0.34
        // Long enough to contain its own landing. `settles` confirms a hand
        // has stopped by requiring `settleSeconds` of quiet after it, and a
        // hand that stops at frame 55 of 70 does not leave room for that at
        // sixty frames a second. It used to squeak through because the old
        // walk-back moved the start of that count earlier, which it only
        // ever managed on noiseless synthetic frames like these: measured on
        // climb0514 it moved none of eleven real contacts. So the clip grew
        // rather than the gate shrinking.
        for i in 0..<96 {
            let t = Double(i) / 60
            let s = Double(i)
            // A parabola peaking at frame 45.
            let y = 0.80 - 0.009 * s + 0.0001 * s * s
            let hy: Double
            if i < k - 6 { hy = low }
            else if i < k { hy = low + (high - low) * Double(i - (k - 6)) / 6 }
            else { hy = high }
            frames.append(body(t, y, hand: hy))
        }
        return (frames, frames.map(\.time))
    }

    @Test func landingWhileStillRisingReadsAsEarly() {
        let (frames, times) = throwClip(handStopsAt: 30)
        let offsets = MetricsEngine.deadpointOffsets(frames: frames, times: times)
        #expect(!offsets.isEmpty, "no dynamic move was read at all")
        #expect(offsets.allSatisfy { $0 < 0 },
                "a hand landing while the body rose read as \(offsets)")
    }

    @Test func landingAfterTheTurnReadsAsLate() {
        let (frames, times) = throwClip(handStopsAt: 55)
        let offsets = MetricsEngine.deadpointOffsets(frames: frames, times: times)
        #expect(!offsets.isEmpty, "no dynamic move was read at all")
        #expect(offsets.allSatisfy { $0 > 0 },
                "a hand landing after the body turned over read as \(offsets)")
    }

    /// And on the clip that exposed it, both moves are early, because the
    /// centre of mass is still rising through both catches.
    @Test func theClipThatExposedItReadsAsEarly() throws {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "climb0514", withExtension: "json"))
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        let f = MetricsEngine.ascent(PoseTracker.smooth(
            PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
            .filter { $0.com != nil }
        let offsets = MetricsEngine.deadpointOffsets(frames: f, times: f.map(\.time))
        #expect(offsets.count == 2, "climb0514 has two dynamic moves; found \(offsets.count)")
        #expect(offsets.allSatisfy { $0 < 0 },
                "the centre of mass rises through both catches; offsets were \(offsets)")
    }
}
