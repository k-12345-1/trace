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
    ///
    /// katie0676's excursion was watched: she stands up at 4.81s and is back
    /// in the same crouch at 5.91s. This is a claim about the climbing.
    @Test func theClipsWithExcursionsStillReportThem() throws {
        for name in ["climb0514", "katie0676"] {
            let r = try #require(WasteEngine.read(frames: try climbing(name)))
            #expect(!r.isEmpty, "\(name) lost its round trips")
            #expect(r.share > 0.05, "\(name) reports only \(r.share) of travel wasted")
        }
    }

    /// realclimb reports the most round trips of anything in the set, and its
    /// video does not exist, so nobody can say whether that is true of the
    /// climbing.
    ///
    /// Kept, because a clip that exercises a detector harder than any other is
    /// worth having, and separated, because what it pins is that today's
    /// reading has not moved by accident. It is not evidence that the reading
    /// is right. If a correction ever changes it, that is a thing to look at
    /// rather than a regression to undo, and this comment is the only warning
    /// a future reader would get.
    @Test func realclimbStillReadsTheSameAlthoughNobodyCanCheckIt() throws {
        let r = try #require(WasteEngine.read(frames: try climbing("realclimb")))
        #expect(!r.isEmpty)
        #expect(r.share > 0.05)
    }

    /// climb0514 contains an excursion that was checked against the footage
    /// and is real: she leaves a position at 17.6 seconds, drops down and out,
    /// and is back by 21.3 having travelled a couple of torso lengths for
    /// nothing. It reaches 0.46 of a torso from the point it returns to.
    ///
    /// It used to be missed, because the bar stood at 0.50. The bar is 0.45
    /// and it is reported. This pins the one excursion in the footage that is
    /// both real and verified, so a change to the bar has to be deliberate.
    @Test func theVerifiedExcursionIsReported() throws {
        let r = try #require(WasteEngine.read(frames: try climbing("climb0514")))
        let hit = r.excursions.first { $0.start > 17.0 && $0.start < 18.2 }
        let e = try #require(hit, "climb0514 lost the excursion at 17.6s")
        #expect(e.end > 21.0 && e.end < 21.6)
        #expect(e.travel > 2.0)
        #expect(WasteEngine.minimumAmplitude <= 0.46,
                "the bar is back above the verified excursion at 17.6s")
    }

    /// And the clips that miss by a long way are not near the line, so no
    /// small change to it would start inventing trips on them.
    @Test func theOthersAreNotNearTheLine() throws {
        for name in ["katie0672", "katie0673", "katie0674"] {
            let r = WasteEngine.read(frames: try climbing(name))
            #expect(r?.isEmpty ?? true, "\(name) reports \(r?.excursions.count ?? 0) round trips")
        }
        // Those three report nothing at 0.35 either, so the bar has room to
        // come down before it starts finding anything on them.
        #expect(WasteEngine.minimumAmplitude >= 0.35)
    }

    /// The travel bar decides nothing on this footage, and that is pinned so
    /// that the day it starts deciding is a day somebody hears about.
    ///
    /// Walking every departure-and-return the search finds across the six
    /// clips, forty-two of them: five kept, twenty-eight failing both bars,
    /// nine failing the amplitude bar alone, none failing this one alone. So
    /// dropping it to nothing changes no reading anywhere, and every call is
    /// made by minimumAmplitude. That is where the scrutiny belongs.
    @Test func theTravelBarDecidesNothing() throws {
        for name in ["climb0514", "katie0672", "katie0673", "katie0674",
                     "katie0676", "realclimb"] {
            let frames = try climbing(name)
            let asItIs = WasteEngine.read(frames: frames)
            let withoutIt = WasteEngine.read(frames: frames, travel: 0)
            #expect(asItIs?.excursions.count == withoutIt?.excursions.count,
                    "\(name): the travel bar is now deciding cases")
            #expect(abs((asItIs?.share ?? 0) - (withoutIt?.share ?? 0)) < 1e-9,
                    "\(name): the travel bar now changes the share")
        }
    }

    /// The bar filters excursions. It must not choose them.
    ///
    /// It used to do both: the search tested departure against this same
    /// number, so raising it moved where an excursion ended, which moved where
    /// the next one began. On katie0676 going from 0.30 to 0.35 took the
    /// reading from three excursions to four and from 28 percent of travel to
    /// 40. A climber saw a different share of their climbing called wasted for
    /// a reason that had nothing to do with their climbing.
    ///
    /// Raising the bar may now only take excursions away.
    @Test func raisingTheBarCannotAddAnExcursion() throws {
        for name in ["climb0514", "katie0672", "katie0673", "katie0674", "katie0676", "realclimb"] {
            let frames = try climbing(name)
            var previous = Int.max
            var previousShare = Double.infinity
            for bar in stride(from: 0.30, through: 0.70, by: 0.05) {
                let r = WasteEngine.read(frames: frames, amplitude: bar)
                let count = r?.excursions.count ?? 0
                let share = r?.share ?? 0
                #expect(count <= previous,
                        "\(name): bar \(bar) reports \(count) where \(previous) was reported lower down")
                #expect(share <= previousShare + 1e-9,
                        "\(name): bar \(bar) wastes \(share) where \(previousShare) was wasted lower down")
                previous = count
                previousShare = share
            }
        }
    }
}
