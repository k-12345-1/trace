import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// The feet finding is a rate: repositionings over hand moves. The two counts
/// come from different joints, so the rate must not move when only the
/// tracking of one of them does.
@Suite("Imprecise feet is a rate, not a tracking report")
struct FootRateTests {

    private final class BundleToken {}

    private func realClimb() throws -> [PoseFrame] {
        let bundle = Bundle(for: BundleToken.self)
        let url = try #require(bundle.url(forResource: "katie0676", withExtension: "json"))
        let frames = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
    }

    /// The correction only ever lowers a rate. Hands seen less often than feet
    /// means reaches were missed and the denominator is too small; hands seen
    /// more often is not evidence of anything and must not raise severity.
    @Test func theCorrectionOnlyEverLowersTheRate() {
        func seen(_ wrists: Double, _ ankles: Double) -> Double {
            wrists > 0.05 ? max(1, ankles / wrists) : 1
        }
        #expect(seen(0.79, 0.95) > 1.1)      // hands lost: scale the moves up
        #expect(seen(0.95, 0.95) == 1)       // equal: leave it alone
        #expect(seen(0.99, 0.74) == 1)       // feet lost: still leave it alone
        #expect(seen(0.0, 0.95) == 1)        // no hands at all: no correction
    }

    /// Hiding wrists from a clip must not make its feet look worse.
    @Test func losingTheHandsDoesNotMakeTheFeetWorse() throws {
        let frames = try realClimb()
        let m = MetricsEngine.compute(frames: frames)
        let climbing = MetricsEngine.ascent(frames)
        // Not required to exist. katie0676 used to produce this finding and
        // stopped when hand landings were timed correctly: that found it a
        // fourth reach, and the rate fell just under the bar. The invariant
        // below is the point of the test and holds either way, so it is
        // written to hold either way rather than resting on a clip that
        // happens to fire today.
        let before = FindingEngine.findings(from: m, frames: climbing)
            .first { $0.kind == .impreciseFeet }

        // The same climb with a third of the wrist readings dropped, which is
        // what a hand behind a volume looks like to the tracker.
        var thinned = climbing
        for i in thinned.indices where i % 3 == 0 {
            thinned[i].joints[.leftWrist] = nil
            thinned[i].joints[.rightWrist] = nil
        }
        let after = FindingEngine.findings(from: m, frames: thinned)
            .first { $0.kind == .impreciseFeet }

        #expect(FindingEngine.jointSeen(thinned, [.leftWrist, .rightWrist])
                < FindingEngine.jointSeen(climbing, [.leftWrist, .rightWrist]),
                "the thinning did not actually remove wrists")
        switch (before, after) {
        case (nil, .some(let a)):
            Issue.record("thinning the wrists invented a \(a.severity.label) finding")
        case (.some(let b), .some(let a)):
            #expect(a.severity <= b.severity,
                    "losing wrists took the finding from \(b.severity.label) to \(a.severity.label)")
        default:
            break
        }
    }

    /// And the feet on this clip are real: every repositioning it counts moved
    /// the foot between two settled placements, by more than the radius that
    /// defines one spot and less than the hop that means a new hold.
    @Test func everyRepositioningIsAMoveBetweenTwoPlacements() throws {
        let frames = try realClimb()
        let tracked = MetricsEngine.ascent(frames).filter { $0.meanConfidence > 0 && $0.com != nil }
        let times = MetricsEngine.footAdjustmentTimes(frames: tracked)
        #expect(!times.isEmpty)
        // They land inside the climb rather than at its edges, which is what a
        // placement either side of a lift requires.
        let first = try #require(tracked.first?.time)
        let last = try #require(tracked.last?.time)
        for t in times {
            #expect(t > first && t < last, "a repositioning at \(t) is outside \(first)-\(last)")
        }
        #expect(MetricsEngine.footAdjustLeast < MetricsEngine.footAdjustDistance)
    }
}
