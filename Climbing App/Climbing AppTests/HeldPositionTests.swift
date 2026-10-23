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

    /// The same for the lock-off: bent arms are everywhere and reach past the
    /// bar, and a bent arm with the hand still never passes about half a
    /// second on any clip.
    @Test func nobodyHoldsALockOff() throws {
        var longestBentAnywhere = 0.0
        for name in Self.clips {
            let f = try frames(name)
            let torso = try #require(MetricsEngine.medianTorso(f))
            for (sh, el, wr) in arms {
                let still = TechniqueEngine.handStillnessForTesting(wr, in: f, torso: torso)
                var bentRun: Double?, heldRun: Double?
                var bent = 0.0, held = 0.0
                for (i, fr) in f.enumerated() {
                    var isBent = false
                    if let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) {
                        let a = MetricsEngine.angle(at: e, from: s, to: w)
                        isBent = a >= MetricsEngine.plausibleElbow && a < TechniqueEngine.lockOffAngle
                    }
                    if isBent { if bentRun == nil { bentRun = fr.time } }
                    else if let r = bentRun { bent = max(bent, fr.time - r); bentRun = nil }
                    let isHeld = isBent && i < still.count && still[i]
                    if isHeld { if heldRun == nil { heldRun = fr.time } }
                    else if let r = heldRun { held = max(held, fr.time - r); heldRun = nil }
                }
                longestBentAnywhere = max(longestBentAnywhere, bent)
                #expect(held < 1.0, "\(name) holds a lock-off for \(held)s")
                #expect(held < TechniqueEngine.lockOffHeld)
            }
        }
        // The bend itself is not the rare part: somebody climbs with a bent
        // arm for longer than the bar on this footage.
        #expect(longestBentAnywhere > TechniqueEngine.lockOffHeld,
                "no clip bends an arm for \(TechniqueEngine.lockOffHeld)s, so this proves nothing")
    }
}
