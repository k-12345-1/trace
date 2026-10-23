import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// Two findings say nothing on every clip: elbows flared and lock-off held.
///
/// Silence is only trustworthy when you know what produced it. Both are
/// conjunctions, and the parts can be measured separately: on this footage the
/// shape of each fault does occur, and what rejects it is the requirement that
/// it be held with the hand on a hold. These pin that, so a change that makes
/// either fire has to be a change somebody meant.
@Suite("Held positions, and why the clips do not contain them")
struct HeldPositionTests {

    private final class BundleToken {}
    private static let clips = ["climb0514", "katie0672", "katie0673",
                                "katie0674", "katie0676", "realclimb"]

    private func frames(_ name: String) throws -> [PoseFrame] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json"))
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return MetricsEngine.ascent(PoseTracker.smooth(
            PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
            .filter { $0.com != nil }
    }

    private let arms = [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                        (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)]

    /// The elbow really does get well off the line on every clip, so the
    /// threshold is not sitting somewhere a climber never reaches.
    @Test func theElbowDoesGoOutOnRealClimbing() throws {
        for name in Self.clips {
            let f = try frames(name)
            let torso = try #require(MetricsEngine.medianTorso(f))
            var peak = 0.0
            for fr in f {
                for (sh, el, wr) in arms {
                    guard let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) else { continue }
                    peak = max(peak, TechniqueEngine.elbowOffLine(shoulder: s, elbow: e, wrist: w) / torso)
                }
            }
            #expect(peak >= TechniqueEngine.flareAbove,
                    "\(name) never gets an elbow past the bar at all; peak was \(peak)")
        }
    }

    /// And what keeps the finding quiet is that nobody holds it long enough.
    ///
    /// Measured with the run rule the detector itself uses, which tolerates a
    /// gap in time: at most 0.20 seconds on the five clips whose footage is
    /// in the repo, and 0.57 on realclimb, whose footage is not. The bound
    /// here is the bar itself, so this fails if any clip starts holding one
    /// long enough to be reported, which is the thing somebody should notice.
    @Test func nobodyHoldsAnElbowOut() throws {
        for name in Self.clips {
            let f = try frames(name)
            let torso = try #require(MetricsEngine.medianTorso(f))
            for (sh, el, wr) in arms {
                let still = TechniqueEngine.handStillnessForTesting(wr, in: f, torso: torso)
                let spans = TechniqueEngine.spans(in: f, minimum: 0) { i in
                    guard i < still.count, still[i],
                          let s = f[i].pt(sh), let e = f[i].pt(el), let w = f[i].pt(wr)
                    else { return false }
                    let a = MetricsEngine.angle(at: e, from: s, to: w)
                    guard a >= MetricsEngine.plausibleElbow, a < TechniqueEngine.flareBentBelow
                    else { return false }
                    return TechniqueEngine.elbowOffLine(shoulder: s, elbow: e, wrist: w) / torso
                        >= TechniqueEngine.flareAbove
                }
                let longest = spans.map(\.duration).max() ?? 0
                #expect(longest < TechniqueEngine.flareHeld,
                        "\(name) now holds an elbow out for \(longest)s, past the bar")
            }
        }
    }

    /// The same for the lock-off, but what keeps it quiet is not what this
    /// test used to say.
    ///
    /// It used to assert that a bent arm with the hand still never passes
    /// about half a second on any clip. That was measured with a stillness
    /// test that read frame to frame against a bar set for a windowed
    /// reading, so almost nothing was ever still and the half second was
    /// easy to clear. Read the way the bar was set, bent-and-still runs do
    /// occur, and three of them go past a second.
    ///
    /// So the silence comes from somewhere else, and it is worth pinning
    /// where: a lock-off is one arm holding while the other hand does
    /// something, and on this footage the other hand is either still as well,
    /// which makes it a rest, or not tracked, which makes it unknown. Both
    /// halves are asserted here, because a change that makes the finding fire
    /// has to be a change to one of them.
    @Test func whatKeepsTheLockOffQuietIsTheOtherHand() throws {
        var longestBentAndStill = 0.0
        for name in Self.clips {
            let f = try frames(name)
            let torso = try #require(MetricsEngine.medianTorso(f))
            for (sh, el, wr) in arms {
                let still = TechniqueEngine.handStillnessForTesting(wr, in: f, torso: torso)
                let spans = TechniqueEngine.spans(in: f, minimum: 0) { i in
                    guard i < still.count, still[i],
                          let s = f[i].pt(sh), let e = f[i].pt(el), let w = f[i].pt(wr)
                    else { return false }
                    let a = MetricsEngine.angle(at: e, from: s, to: w)
                    return a >= MetricsEngine.plausibleElbow && a < TechniqueEngine.lockOffAngle
                }
                longestBentAndStill = max(longestBentAndStill, spans.map(\.duration).max() ?? 0)
            }
            // And the detector, which also asks about the other hand, reports
            // none of them. This is the climber-facing half: it fails if any
            // clip starts being told it held a lock-off, which is the thing
            // somebody should look at rather than accept.
            #expect(TechniqueEngine.read(frames: f).longestLockOff == nil,
                    "\(name) now reports a held lock-off")
        }
        // The shape is not the rare part, so the silence above is about the
        // other hand rather than about nobody ever bending an arm.
        #expect(longestBentAndStill >= 1.0,
                "no clip holds a bent arm still for even a second, so the test above proves nothing")
    }
}
