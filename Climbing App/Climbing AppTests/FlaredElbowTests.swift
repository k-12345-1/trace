import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// Elbows out, as a side-on camera can see it.
///
/// The old condition asked for the elbow above the shoulder and the wrist
/// below it at once, which is close to a contradiction: across five clips it
/// was true in one arm frame out of 3,078, so the finding could never fire.
/// These are the shapes it has to tell apart, built by hand rather than taken
/// from a clip, because the clips contain no chicken wing to learn from.
@Suite("A flared elbow is the elbow off the line, not above the shoulder")
struct FlaredElbowTests {

    private func off(_ s: CGPoint, _ e: CGPoint, _ w: CGPoint) -> Double {
        TechniqueEngine.elbowOffLine(shoulder: s, elbow: e, wrist: w)
    }

    /// A straight arm has its elbow on the line, whichever way it points.
    @Test func aStraightArmIsNotFlared() {
        // Hand above the shoulder, arm straight up.
        #expect(abs(off(CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.5, y: 0.4), CGPoint(x: 0.5, y: 0.3))) < 0.001)
        // Hand out to the side, arm straight.
        #expect(abs(off(CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.6, y: 0.5), CGPoint(x: 0.7, y: 0.5))) < 0.001)
    }

    /// A chicken wing: the hand is on a hold up and to the side, and the elbow
    /// is pushed out above the line between shoulder and hand.
    @Test func anElbowPushedOutIsFlared() {
        let shoulder = CGPoint(x: 0.50, y: 0.50)
        let wrist = CGPoint(x: 0.66, y: 0.38)
        let flared = off(shoulder, CGPoint(x: 0.54, y: 0.36), wrist)
        #expect(flared > 0, "the elbow above the line read as \(flared)")
        // And it clears the bar once a torso is about a fifth of the frame.
        #expect(flared / 0.20 >= TechniqueEngine.flareAbove)
    }

    /// The same hold, the same hand, elbow dropped under the line: the thing
    /// coaches ask for, and it must not read as a flare.
    @Test func anElbowDroppedUnderTheLineIsNotFlared() {
        let shoulder = CGPoint(x: 0.50, y: 0.50)
        let wrist = CGPoint(x: 0.66, y: 0.38)
        let dropped = off(shoulder, CGPoint(x: 0.62, y: 0.50), wrist)
        #expect(dropped < 0, "a dropped elbow read as \(dropped) off the line")
    }

    /// The mirror image reads the same, so a flare is a flare on either arm.
    @Test func eitherArmReadsTheSame() {
        let s = CGPoint(x: 0.50, y: 0.50)
        let right = off(s, CGPoint(x: 0.54, y: 0.36), CGPoint(x: 0.66, y: 0.38))
        let left = off(s, CGPoint(x: 0.46, y: 0.36), CGPoint(x: 0.34, y: 0.38))
        #expect(abs(right - left) < 1e-9, "\(right) one side and \(left) the other")
    }

    /// And the detector stays quiet on every clip in the fixtures, which is
    /// what a provisional threshold has to do. If a clip is added that does
    /// contain a chicken wing, this is the test to change.
    @Test func itSaysNothingOnTheClipsWeHave() throws {
        final class Token {}
        for name in ["climb0514", "katie0672", "katie0673", "katie0674", "katie0676", "realclimb"] {
            guard let url = Bundle(for: Token.self).url(forResource: name, withExtension: "json")
            else { continue }
            let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
            let frames = MetricsEngine.ascent(PoseTracker.smooth(
                PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
            let t = TechniqueEngine.read(frames: frames)
            #expect(t.flaredSeconds == 0, "\(name) now reports \(t.flaredSeconds)s of flared elbow")
        }
    }
}
