import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// What the ascent trim keeps, and what it still throws away.
///
/// It used to cut at the first approach to the high point, which is right
/// about topping out and walking away and could not tell that from coming
/// down mid-attempt and going again. A spliced climb, down-climb, climb again
/// lost two thirds of itself and reported nothing wasted.
///
/// `reattemptDepth` now moves the cut past a return to the top that follows a
/// real drop, and leaves milling about at the top where it was. These hold
/// both halves of that.
@Suite("What the ascent trim keeps")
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

    @Test func aReClimbToTheSameHeightIsMeasured() throws {
        let b = try base()
        let torso = try #require(MetricsEngine.medianTorso(b.filter { $0.com != nil }))
        let clip = spliced(b, higherAfter: false, torso: torso)

        // The clip survives the trim: the return to the top follows a real
        // drop, so it is a second attempt and not a top-out.
        let kept = MetricsEngine.ascent(clip)
        #expect(Double(kept.count) / Double(clip.count) > 0.8,
                "the trim kept only \(kept.count) of \(clip.count)")

        // And the down-climb and re-climb cost something.
        let r = try #require(WasteEngine.read(frames: kept))
        #expect(r.share > 0.1,
                "a down-climb and re-climb to the same height read as \(r.share) of travel")
    }

    /// The same movement with the last leg going higher, which was always
    /// seen. Kept as the control.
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

extension AscentScopeTests {
    /// And the thing the trim is for still works: milling about at the top is
    /// not climbing and is still cut. On every clip in the bundle the body
    /// dips at most a fifth of a torso between its first and last moment near
    /// the peak, so none of them should keep their top-out.
    @Test func toppingOutIsStillTrimmed() throws {
        final class Token {}
        for name in ["climb0514", "katie0672", "katie0673", "katie0674", "katie0676", "realclimb"] {
            guard let url = Bundle(for: Token.self).url(forResource: name, withExtension: "json")
            else { continue }
            let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
            let clean = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let kept = MetricsEngine.ascent(clean)
            #expect(kept.count < clean.count,
                    "\(name) kept its whole clip; the trim stopped trimming")
        }
    }
}
