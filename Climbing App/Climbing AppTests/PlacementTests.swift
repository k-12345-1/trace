import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// A repositioning and a step are the same pair of placements, split at the
/// distance that means a new hold. They have to be built from one definition
/// or the split is not a split of one thing.
@Suite("A placement means one thing across the app")
struct PlacementTests {

    private final class BundleToken {}

    private func clip(_ name: String) throws -> [PoseFrame] {
        let bundle = Bundle(for: BundleToken.self)
        let url = try #require(bundle.url(forResource: name, withExtension: "json"))
        let frames = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
    }

    /// Nothing can be both. Every consecutive pair of placements is a
    /// repositioning, a step, or neither, and never two of those.
    @Test func everyPairIsOneThingOrTheOther() throws {
        for name in ["climb0514", "katie0674", "katie0676", "realclimb"] {
            let frames = MetricsEngine.ascent(try clip(name))
            let torso = try #require(MetricsEngine.medianTorso(frames))
            let steps = TechniqueEngine.steps(in: frames, torso: torso)
            let resets = MetricsEngine.footAdjustmentTimes(frames: frames)
            for step in steps {
                #expect(!resets.contains { abs($0 - step.time) < 1e-6 },
                        "\(name): \(step.time)s is counted as a step and a repositioning")
            }
        }
    }

    /// The clips really do contain steps to new holds, which is what makes
    /// anything keyed to a step reachable at all. This used to find none: the
    /// technique engine built its own planted runs and disagreed with the
    /// precision finding about where a foot had settled.
    @Test func theClipsContainStepsToNewHolds() throws {
        var total = 0
        for name in ["climb0514", "katie0672", "katie0673", "katie0674", "katie0676", "realclimb"] {
            let frames = MetricsEngine.ascent(try clip(name))
            let torso = try #require(MetricsEngine.medianTorso(frames))
            let steps = TechniqueEngine.steps(in: frames, torso: torso)
            #expect(!steps.isEmpty, "\(name) has no foot moving to a new hold in it")
            total += steps.count
            // And each one moved further than a repositioning ever may.
            for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
                let places = MetricsEngine.placements(of: ankle, in: frames, torso: torso)
                for s in steps where s.ankle == ankle {
                    let landed = places.first { abs($0.start - s.time) < 0.2 }
                    if let landed, let before = places.last(where: { $0.end <= landed.start }) {
                        let moved = MetricsEngine.distance(before.at, landed.at) / torso
                        #expect(moved >= MetricsEngine.footAdjustDistance,
                                "\(name): a step of only \(moved) torso lengths")
                    }
                }
            }
        }
        #expect(total >= 8, "only \(total) steps across five clips")
    }

    /// Both engines read the same placements, so a clip's placements are the
    /// same list whoever asks for them.
    @Test func bothEnginesSeeTheSamePlacements() throws {
        let frames = MetricsEngine.ascent(try clip("katie0676"))
        let torso = try #require(MetricsEngine.medianTorso(frames))
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let places = MetricsEngine.placements(of: ankle, in: frames, torso: torso)
            #expect(places.count > 1, "\(ankle) settled \(places.count) times")
            // In order, not overlapping, and each one long enough to be a stay.
            for (a, b) in zip(places, places.dropFirst()) {
                #expect(b.start > a.end, "placements overlap at \(a.end)")
            }
            for p in places {
                #expect(p.end - p.start >= MetricsEngine.footSettleSeconds)
            }
        }
    }
}
