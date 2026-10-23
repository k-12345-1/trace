import Testing
import Foundation
@testable import ClimbingApp

/// What counts as a foot step for the technique readings.
@Suite("Foot steps")
struct StepTests {
    /// The left foot, planted, then where you put it.
    private func frame(t: Double, leftAnkle: CGPoint) -> PoseFrame {
        let base = Fixture.body(t: t, comY: 0.5, feetX: 0.5, wrist: CGPoint(x: 0.5, y: 0.3))
        var joints = base.joints
        joints[.leftAnkle] = Fixture.joint(leftAnkle.x, leftAnkle.y)
        return PoseFrame(time: t, joints: joints, com: base.com, meanConfidence: 0.9)
    }

    /// A step of a torso counts; a leap of four torsos in a few frames is
    /// the tracker handing the ankle to the other leg, and does not.
    @Test func anImpossibleStepIsNotAStep() throws {
        let frames = (0..<150).map { i -> PoseFrame in
            let t = Double(i) / 30
            // Planted a second; a step of 0.2 up (a torso is about 0.2
            // here); planted a second; a leap of 0.8; planted a second.
            let y: Double = i < 30 ? 0.69 : i < 34 ? 0.69 - 0.05 * Double(i - 29) : i < 90 ? 0.49 : i < 94 ? 0.49 - 0.2 * Double(i - 89) : -0.31
            return frame(t: t, leftAnkle: CGPoint(x: 0.5, y: y))
        }
        let torso = try #require(MetricsEngine.medianTorso(frames))
        let steps = TechniqueEngine.steps(in: frames, torso: torso)
        let left = steps.filter { $0.ankle == .leftAnkle }
        #expect(left.count == 1, "\(left.map(\.time))")
        #expect(left.first.map { abs($0.time - 1.1) < 0.2 } == true)
    }

    private final class StepToken {}

    /// `beforeThrow` hides a high step on the grounds that a high foot ahead
    /// of a dynamic move is where the move comes from rather than a fault.
    ///
    /// It can only ever hide a finding, never produce one, so nothing fails
    /// if it is wrong and nobody would notice. Across the six clips it hides
    /// nothing at all: five steps are called high and none of the ones it
    /// could have suppressed was near hip height to begin with. It is a rule
    /// with no evidence under it that happens to be dormant, which is the
    /// same position minimumTravel is in.
    ///
    /// It is dormant, but not by a wide margin, which was found by accident
    /// while checking that the snapshot test could fail. Raising
    /// `highStepNearHips` from 0.35 to 0.50 produces no change at all in what
    /// any climber is shown, because the one step that newly qualifies is
    /// climb0514 at 16.58s, 0.46 torsos below the hips, and `beforeThrow`
    /// hides it. So at the current bar this rule hides nothing, and a tenth
    /// of a torso higher it would hide a finding. Worth knowing before
    /// anybody moves that bar and reads the lack of change as the bar not
    /// mattering.
    ///
    /// Pinned so that the day it starts hiding a finding somebody hears about
    /// it, rather than a climber quietly stopping being told something.
    @Test func theThrowRuleHidesNothing() throws {
        let bundle = Bundle(for: StepToken.self)
        for name in ["climb0514", "katie0672", "katie0673", "katie0674",
                     "katie0676", "realclimb"] {
            guard let url = bundle.url(forResource: name, withExtension: "json"),
                  let raw = try? JSONDecoder().decode([PoseFrame].self,
                                                      from: Data(contentsOf: url))
            else { continue }
            let frames = MetricsEngine.ascent(PoseTracker.smooth(
                PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
            guard let torso = MetricsEngine.medianTorso(frames), torso > 0.01 else { continue }
            for step in TechniqueEngine.steps(in: frames, torso: torso) {
                guard let below = step.belowHips else { continue }
                let nearHips = below <= TechniqueEngine.highStepNearHips
                #expect(!(nearHips && step.beforeThrow),
                        "\(name) at \(step.time)s: a step near hip height is now being hidden by the throw rule")
            }
        }
    }
}
