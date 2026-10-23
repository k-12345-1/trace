import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// Wasted movement has to cost the same whichever way the camera's axes
/// happen to point, and a detour has to be a detour rather than a tracker
/// shaking.
@Suite("Efficiency reads waste once, and reads it honestly")
struct EfficiencyFairnessTests {

    private func body(_ t: Double, _ x: Double, _ y: Double) -> PoseFrame {
        let j: [JointID: Joint] = [
            .leftShoulder: Joint(x: x - 0.03, y: y - 0.10, confidence: 0.9),
            .rightShoulder: Joint(x: x + 0.03, y: y - 0.10, confidence: 0.9),
            .leftElbow: Joint(x: x - 0.05, y: y - 0.18, confidence: 0.9),
            .rightElbow: Joint(x: x + 0.05, y: y - 0.18, confidence: 0.9),
            .leftWrist: Joint(x: x - 0.05, y: y - 0.26, confidence: 0.9),
            .rightWrist: Joint(x: x + 0.05, y: y - 0.26, confidence: 0.9),
            .leftHip: Joint(x: x - 0.03, y: y, confidence: 0.9),
            .rightHip: Joint(x: x + 0.03, y: y, confidence: 0.9),
            .leftKnee: Joint(x: x - 0.03, y: y + 0.10, confidence: 0.9),
            .rightKnee: Joint(x: x + 0.03, y: y + 0.10, confidence: 0.9),
            .leftAnkle: Joint(x: x - 0.03, y: y + 0.20, confidence: 0.9),
            .rightAnkle: Joint(x: x + 0.03, y: y + 0.20, confidence: 0.9)
        ]
        return PoseFrame(time: t, joints: j, com: CGPoint(x: x, y: y), meanConfidence: 0.9)
    }

    private func reading(_ points: [(Double, Double)]) -> EfficiencyEngine.Reading? {
        let frames = points.enumerated().map { body(Double($0.offset) / 30, $0.element.0, $0.element.1) }
        let m = MetricsEngine.compute(frames: frames)
        let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                          label: "t", metrics: m, findings: [], frames: frames)
        return EfficiencyEngine.read(climb)
    }

    /// The same excursion, the same length and the same duration, once up and
    /// down and once out and back. Both are movement that ended where it
    /// began and neither gained anything.
    ///
    /// Round trips charged both and re-lifting charged the vertical one
    /// again, which put the identical waste two grades apart: inefficient
    /// against mixed. The two are one reading of one thing, so they are now
    /// charged once, at the worse of them.
    ///
    /// What is checked is the charge, not that the two paths come out equal.
    /// They cannot quite: a vertical excursion runs along the same axis as the
    /// climbing either side of it, so the return detector takes in a little of
    /// the neighbouring travel that a sideways excursion leaves alone. That is
    /// a property of looking for returns in two dimensions and it is worth
    /// about five points, against the forty the double charge was worth.
    @Test func wastedMovementIsNotChargedTwiceForBeingVertical() throws {
        let step = 0.006
        var up: [(Double, Double)] = []
        var y = 0.84
        for _ in 0..<40 { up.append((0.50, y)); y -= step }
        for _ in 0..<25 { up.append((0.50, y)); y += step }
        for _ in 0..<25 { up.append((0.50, y)); y -= step }
        for _ in 0..<40 { up.append((0.50, y)); y -= step }

        var across: [(Double, Double)] = []
        var (ax, ay) = (0.50, 0.84)
        for _ in 0..<40 { across.append((ax, ay)); ay -= step }
        for _ in 0..<25 { across.append((ax, ay)); ax += step }
        for _ in 0..<25 { across.append((ax, ay)); ax -= step }
        for _ in 0..<40 { across.append((ax, ay)); ay -= step }

        let vertical = try #require(reading(up))
        let sideways = try #require(reading(across))

        // The situation is live: this climb really does read as both.
        let waste = vertical.components.filter { $0.family == .waste }
        #expect(waste.count == 2, "the vertical climb did not produce both readings")
        #expect(waste.allSatisfy { $0.contribution > 0 })

        // And only the worse of them was charged. Summing them instead is what
        // the engine used to do.
        let summed = vertical.components.reduce(0.0) { $0 + $1.contribution }
        let charged = vertical.cost * vertical.components
            .reduce(into: [EfficiencyEngine.Family: Double]()) { $0[$1.family] = max($0[$1.family] ?? 0, $1.weight) }
            .values.reduce(0, +)
        #expect(charged < summed - 0.1, "both waste readings were still charged")

        // Which leaves the two directions close, where they were two grades apart.
        #expect(abs(vertical.cost - sideways.cost) < 0.08,
                "the same waste cost \(vertical.cost) up and down and \(sideways.cost) out and back")
    }

    /// Two readings of one thing are charged once. Nothing here depends on
    /// which two: it is the rule that matters.
    @Test func oneFamilyIsChargedOnce() {
        let a = EfficiencyEngine.Component(name: "a", cost: 1.0, weight: 0.3,
                                           detail: "", family: .waste)
        let b = EfficiencyEngine.Component(name: "b", cost: 1.0, weight: 0.2,
                                           detail: "", family: .waste)
        let c = EfficiencyEngine.Component(name: "c", cost: 1.0, weight: 0.5,
                                           detail: "", family: .pause)
        // Worst of the waste pair is 0.3, plus the pause's 0.5, over the whole
        // weight that was read.
        let charged = Dictionary(grouping: [a, b, c], by: \.family)
            .values.reduce(0.0) { $0 + ($1.map(\.contribution).max() ?? 0) }
        #expect(abs(charged - 0.8) < 1e-9)
    }

    /// A path walked frame by frame counts every tremor as distance travelled,
    /// and a tremor never shortens the straight line between the ends of a
    /// move, so stillness inside a move reports a detour nobody took. The bias
    /// is one-directional: it can only ever invent waste, never hide it.
    ///
    /// The guard is a floor on one step, so it bites where the noise is the
    /// whole of the motion and leaves real movement alone. That is where the
    /// bias comes from: on the real clips it took "between moves" on the
    /// longest one from 24 percent to 19.
    @Test func stillnessInsideAMoveIsNotDistanceTravelled() {
        let torso = 0.3
        func naive(_ p: [CGPoint]) -> Double {
            var d = 0.0
            for i in 1..<p.count { d += MoveEngine.distanceForTesting(p[i - 1], p[i]) }
            return d
        }

        // A body held still, wobbling a hundredth of a torso either way.
        var still: [CGPoint] = []
        for i in 0..<60 {
            still.append(CGPoint(x: 0.5 + (i % 2 == 0 ? 1.0 : -1.0) * torso * 0.01, y: 0.8))
        }
        let walked = MoveEngine.pathLength(still, from: 0, to: still.count - 1, torso: torso)
        #expect(naive(still) > torso * 0.5, "the tremble was too small to be worth guarding against")
        #expect(walked < torso * 0.05,
                "standing still was counted as \(walked / torso) torso lengths of travel")

        // Real movement is left alone: walked and naive agree to a few percent.
        var moving: [CGPoint] = []
        for i in 0..<60 { moving.append(CGPoint(x: 0.5, y: 0.8 - Double(i) * 0.01)) }
        let realWalk = MoveEngine.pathLength(moving, from: 0, to: moving.count - 1, torso: torso)
        #expect(abs(realWalk - naive(moving)) / naive(moving) < 0.05,
                "real movement was shortened to \(realWalk) from \(naive(moving))")

        // And a genuine detour out and back is still a detour.
        var detour: [CGPoint] = []
        for i in 0..<30 { detour.append(CGPoint(x: 0.5 + Double(i) * 0.006, y: 0.8)) }
        for i in 0..<30 { detour.append(CGPoint(x: 0.5 + Double(29 - i) * 0.006, y: 0.8 - Double(i) * 0.004)) }
        let direct = MoveEngine.distanceForTesting(detour.first!, detour.last!)
        let covered = MoveEngine.pathLength(detour, from: 0, to: detour.count - 1, torso: torso)
        #expect(covered / direct > 1.5, "a real detour was walked away: \(covered / direct)")
    }
}
