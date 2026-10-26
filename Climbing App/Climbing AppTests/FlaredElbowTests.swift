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
        for name in Fixtures.rated {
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

/// The seconds the climber is told about are wall clock, not arm-seconds.
///
/// Flares are gathered one arm at a time and pooled into one list. Both
/// elbows out at the same moment is one stretch of a climb, and summing the
/// two spans told the climber about twice as much of it as happened, on a
/// bar that only asks for a second and a half.
@Suite("Flared seconds are the climb's, not the sum of the arms'")
struct FlaredSecondsTests {

    private func reading(_ flares: [TechniqueEngine.Span]) -> TechniqueEngine.Reading {
        TechniqueEngine.Reading(upwardReaches: [], feetStayed: [], hipJudged: 0,
                                squareAndBent: [], hipsJudgedForLead: 0, hipsBehind: [],
                                lockOffs: [], flares: flares, steps: [])
    }

    private func span(_ a: Double, _ b: Double) -> TechniqueEngine.Span {
        TechniqueEngine.Span(start: a, end: b)
    }

    /// Both arms out over the same two seconds is two seconds, not four.
    @Test func bothArmsAtOnceCountOnce() {
        let r = reading([span(4.0, 6.0), span(4.2, 5.8)])
        #expect(abs(r.flaredSeconds - 2.0) < 1e-9,
                "two overlapping arms read as \(r.flaredSeconds) seconds")
        #expect(r.flareStretches.count == 1)
    }

    /// Overlapping arms make one stretch, so the window the climber is sent
    /// to covers the whole of it rather than one arm's share.
    @Test func anOverlapWidensTheWindow() {
        let r = reading([span(4.0, 5.5), span(5.0, 7.0)])
        #expect(r.longestFlare?.start == 4.0)
        #expect(r.longestFlare?.end == 7.0)
        #expect(abs(r.flaredSeconds - 3.0) < 1e-9)
    }

    /// Stretches that do not touch still add up, and are still counted apart.
    @Test func separateStretchesStillSum() {
        let r = reading([span(1.0, 2.0), span(8.0, 9.5)])
        #expect(abs(r.flaredSeconds - 2.5) < 1e-9)
        #expect(r.flareStretches.count == 2)
        #expect(r.longestFlare?.duration == 1.5)
    }
}
