import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// Round trips fire on two clips of six. This pins why the others do not, and
/// in particular pins the one that is a near miss, so the threshold cannot
/// drift across a verified real excursion without a test saying so.
@Suite("What the round trip detector is deciding")
struct RoundTripEdgeTests {

    private final class BundleToken {}

    private func climbing(_ name: String) throws -> [PoseFrame] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json"))
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return MetricsEngine.ascent(PoseTracker.smooth(
            PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
    }

    /// The clips that do contain round trips still do.
    @Test func theClipsWithExcursionsStillReportThem() throws {
        for name in ["katie0676", "realclimb"] {
            let r = try #require(WasteEngine.read(frames: try climbing(name)))
            #expect(!r.isEmpty, "\(name) lost its round trips")
            #expect(r.share > 0.05, "\(name) reports only \(r.share) of travel wasted")
        }
    }

    /// climb0514 contains an excursion that was checked against the footage
    /// and is real: she leaves a position at 17.6 seconds, drops down and out,
    /// and is back by 21.3 having travelled a couple of torso lengths for
    /// nothing. It reaches 0.46 of a torso from the point it returns to and
    /// the bar is 0.50, so it is not reported.
    ///
    /// The test does not assert that this is right. It asserts that it is
    /// still the case, so that a change to the bar has to be deliberate: drop
    /// it below 0.46 and this clip starts reporting a trip, and somebody
    /// should mean that rather than discover it.
    @Test func theNearMissIsStillANearMiss() throws {
        let r = try #require(WasteEngine.read(frames: try climbing("climb0514")))
        #expect(r.isEmpty, "climb0514 now reports \(r.excursions.count); the bar moved under it")
        #expect(WasteEngine.minimumAmplitude > 0.46,
                "the bar is now under the excursion at 17.6s on climb0514")
    }

    /// And the clips that miss by a long way are not near the line, so no
    /// small change to it would start inventing trips on them.
    @Test func theOthersAreNotNearTheLine() throws {
        for name in ["katie0672", "katie0673", "katie0674"] {
            let r = WasteEngine.read(frames: try climbing(name))
            #expect(r?.isEmpty ?? true, "\(name) reports \(r?.excursions.count ?? 0) round trips")
        }
        // Measured at 0.35 and below on those three, against a bar of 0.50.
        #expect(WasteEngine.minimumAmplitude - 0.35 > 0.1)
    }
}
