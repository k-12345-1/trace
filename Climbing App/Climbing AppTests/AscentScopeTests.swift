import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// What the ascent trim removes before anything measures it.
///
/// `ascent` keeps the clip up to the first approach to the high point. That is
/// right about topping out and walking away, and it cannot tell that from
/// coming down mid-attempt and going again, so the largest piece of wasted
/// movement in bouldering is invisible unless the second try goes higher.
///
/// Pinned rather than fixed: changing the trim changes what every other
/// measure is taken over.
@Suite("What the ascent trim takes with it")
struct AscentScopeTests {

    private final class BundleToken {}

    private func base() throws -> [PoseFrame] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "katie0673", withExtension: "json"))
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return MetricsEngine.ascent(PoseTracker.smooth(
            PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
    }

    /// climb, down-climb the same line, climb again, with the last leg either
    /// finishing where it did before or going higher.
    private func spliced(_ base: [PoseFrame], higherAfter: Bool, torso: Double) -> [PoseFrame] {
        var out: [PoseFrame] = []
        var t = base.first?.time ?? 0
        let step = max(1e-3, (base.last!.time - t) / Double(max(1, base.count)))
        func push(_ fs: [PoseFrame], lift: Double) {
            for f in fs {
                var g = f
                g.joints = f.joints.mapValues { Joint(x: $0.x, y: $0.y - lift, confidence: $0.confidence) }
                g.com = f.com.map { CGPoint(x: $0.x, y: $0.y - lift) }
                g.time = t; t += step
                out.append(g)
            }
        }
        push(base, lift: 0)
        push(Array(base.reversed().dropFirst().dropLast()), lift: 0)
        push(base, lift: higherAfter ? torso * 1.5 : 0)
        return out
    }

    @Test func aReClimbToTheSameHeightIsNotMeasured() throws {
        let b = try base()
        let torso = try #require(MetricsEngine.medianTorso(b.filter { $0.com != nil }))
        let clip = spliced(b, higherAfter: false, torso: torso)

        // Most of the clip is cut before anything reads it.
        let kept = MetricsEngine.ascent(clip)
        #expect(Double(kept.count) / Double(clip.count) < 0.5,
                "the trim kept \(kept.count) of \(clip.count)")

        // And so the down-climb and the re-climb cost nothing.
        let r = WasteEngine.read(frames: MetricsEngine.ascent(clip))
        #expect((r?.share ?? 0) < 0.01,
                "a down-climb and re-climb to the same height read as \(r?.share ?? 0) of travel")
    }

    /// The same movement, with the last leg going higher than before, is seen.
    /// This is the control: it shows the detector works and the trim is what
    /// hid the other one.
    @Test func aReClimbThatGoesHigherIsMeasured() throws {
        let b = try base()
        let torso = try #require(MetricsEngine.medianTorso(b.filter { $0.com != nil }))
        let clip = spliced(b, higherAfter: true, torso: torso)

        let kept = MetricsEngine.ascent(clip)
        #expect(Double(kept.count) / Double(clip.count) > 0.8,
                "the trim kept only \(kept.count) of \(clip.count)")

        let r = try #require(WasteEngine.read(frames: kept))
        #expect(r.share > 0.05, "the excursion read as \(r.share) of travel")
    }
}
