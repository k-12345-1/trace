import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// A foot fidgeting on one hold is one piece of fidgeting, not six faults.
@Suite("Repositionings are counted by the hold, not by the shuffle")
struct FidgetTests {

    private final class BundleToken {}

    private func clip(_ name: String) throws -> [PoseFrame] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json"))
        return PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(
                try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url)))))
    }

    /// A foot that shuffles five times inside one hold's width is one episode.
    /// A foot that works its way across the wall in the same number of hops is
    /// not, because it did go somewhere.
    @Test func shufflingOnOneHoldCountsOnce() {
        let torso = 0.20
        func frame(_ t: Double, _ x: Double, _ y: Double) -> PoseFrame {
            var j: [JointID: Joint] = [
                .leftShoulder: Joint(x: 0.46, y: 0.50, confidence: 0.9),
                .rightShoulder: Joint(x: 0.54, y: 0.50, confidence: 0.9),
                .leftHip: Joint(x: 0.47, y: 0.70, confidence: 0.9),
                .rightHip: Joint(x: 0.53, y: 0.70, confidence: 0.9),
                .leftAnkle: Joint(x: 0.30, y: 0.93, confidence: 0.9),
                .rightAnkle: Joint(x: x, y: y, confidence: 0.9)
            ]
            j[.leftKnee] = Joint(x: 0.40, y: 0.82, confidence: 0.9)
            j[.rightKnee] = Joint(x: (0.53 + x) / 2, y: (0.70 + y) / 2, confidence: 0.9)
            return PoseFrame(time: t, joints: j, com: CenterOfMass.estimate(joints: j),
                             meanConfidence: 0.9)
        }
        func clipWith(_ spots: [Double]) -> [PoseFrame] {
            var frames: [PoseFrame] = []
            var t = 0.0
            for (n, x) in spots.enumerated() {
                // A second settled on the spot.
                for _ in 0..<60 { frames.append(frame(t, x, 0.93)); t += 1.0 / 60 }
                guard n < spots.count - 1 else { break }
                // Then the foot lifts clear on its way to the next one, which
                // is what ends a placement.
                for i in 0..<18 {
                    let lift = 0.93 - 0.06 * sin(Double(i) / 17 * .pi)
                    let glide = x + (spots[n + 1] - x) * Double(i) / 17
                    frames.append(frame(t, glide, lift)); t += 1.0 / 60
                }
            }
            return frames
        }

        // Five shuffles, each a twentieth of the frame, all inside one hold.
        let fidget = MetricsEngine.footAdjustmentTimes(
            frames: clipWith([0.60, 0.65, 0.70, 0.66, 0.72, 0.68]))
        #expect(fidget.count <= 2, "one hold's fidgeting counted \(fidget.count) times")
        #expect(!fidget.isEmpty, "the fidgeting was not seen at all")

        // The same number of hops, but travelling: each one lands a hold away.
        let travelling = MetricsEngine.footAdjustmentTimes(
            frames: clipWith([0.40, 0.45, 0.58, 0.72, 0.85, 0.98]))
        #expect(travelling.count > fidget.count,
                "a foot crossing the wall counted \(travelling.count), fidgeting counted \(fidget.count)")
    }

    /// On the clip where this was found, the count matches what the footage
    /// shows: eleven repositionings, of which six are one foot on one volume.
    @Test func theClipThatRaisedItReadsAsThreeNotEleven() throws {
        let frames = MetricsEngine.ascent(try clip("katie0676"))
            .filter { $0.meanConfidence > 0 && $0.com != nil }
        let times = MetricsEngine.footAdjustmentTimes(frames: frames)
        #expect(times.count <= 5, "counted \(times.count) where the footage shows three or four")
        #expect(times.count >= 2, "counted \(times.count); the footage shows real fidgeting")
    }
}
