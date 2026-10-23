import Foundation
import CoreGraphics

/// The movement that did not get you anywhere.
///
/// Entropy and path ratio already say *how much* of a climb was wasted, as one
/// number each for the whole thing. Neither says *when*, and a number you
/// cannot point at is hard to act on. This finds the individual excursions: the
/// spans where your center of mass left a position, traveled, and came back to
/// within touching distance of where it started.
///
/// A round trip is the honest definition of wasted movement, because the work
/// of getting somewhere and the work of coming back are both real and the net
/// result is nothing. It also catches the things climbers actually do: reaching
/// for a hold and taking the hand back, dropping down to reset, swaying about
/// while deciding, riding out a swing.
///
/// ## What never reaches this at all
///
/// Round trips are read over `MetricsEngine.ascent`, which keeps the clip up
/// to the first moment the body comes near its high point and drops the rest,
/// on the reasoning that topping out, down-climbing and walking away are not
/// climbing. That reasoning is right about the end of a clip and it cannot
/// tell the end of a clip from the middle of an attempt.
///
/// Measured, by taking a real climb and splicing it into climb, down-climb,
/// climb again:
///
/// - dips and returns to the same height: the trim keeps 32 percent of the
///   clip and this reports 0 percent of travel wasted
/// - dips and then climbs higher than before: the trim keeps 95 percent and
///   this reports 17 percent
///
/// So a climber who gets high, comes down, and climbs back to where they had
/// been has done the most expensive thing in bouldering and none of it is
/// measured. It is seen only when the second attempt goes higher than the
/// first.
///
/// That is worth more than the thresholds below when asking why round trips
/// fire on one clip in six. The excursions that survive to be counted are the
/// ones under the high point; the big ones are gone before this runs.
/// Changing it means changing what `ascent` means for every other measure, so
/// it is written down rather than reached for.
///
/// What it deliberately does not call waste: a pause. Standing still costs
/// forearm strength and the hesitation finding already covers it, but it is not
/// movement and it is not measured here. And nothing here is beta. A round trip
/// may have been the only way to do the move; Trace says what it cost, not that
/// you were wrong.
enum WasteEngine {

    /// Back within this many torso lengths of where it started, and the
    /// excursion has returned rather than gone somewhere.
    static let returnRadius = 0.35
    /// Below this much travel it is tracker noise and small adjustments, not a
    /// trip worth naming.
    static let minimumTravel = 0.8
    /// And it has to have actually gone somewhere first.
    ///
    /// Without this, tracker jitter is waste: a still body wobbling by a
    /// fortieth of a torso length, thirty times a second, accumulates several
    /// torso lengths of "travel" over a few seconds and returns to where it
    /// started every other frame. Requiring the excursion to reach half a torso
    /// length from its start is what tells a round trip from a noise floor.
    static let minimumAmplitude = 0.5
    //
    // Unlike the flare and the lock-off, which the clips miss by ten times
    // over, this one decides a case. On climb0514 the climber leaves a
    // position at 17.6 seconds, drops down and out, and is back in the same
    // place by 21.3 having travelled 2.15 torso lengths for nothing. The
    // frames were pulled and looked at: it is a real excursion, a try that
    // did not work and a recovery. It reaches 0.46 of a torso from the point
    // it returns to, and so is not reported.
    //
    // The next nearest misses on the other clips are 0.35, well clear, and
    // katie0672 never departs and returns at all. So the line currently sits
    // between one verified real excursion and everything else, which means it
    // is the number that decides that clip rather than a formality.
    //
    // Then every other departure and return between 0.30 and 0.75 of a torso
    // was enumerated across all six clips and the renderable ones judged,
    // which is as much calibration as this footage can carry. The labels, by
    // amplitude:
    //
    //   0.55  climb0514 20.1-22.7s   she drops and recovers        real
    //   0.51  climb0514 12.1-13.3s   ambiguous: the centre returns
    //                                but the body ends in a
    //                                different shape
    //   0.46  climb0514 17.6-21.3s   a try that failed and a
    //                                recovery                      real
    //   0.40  climb0514  6.2-8.3s    ambiguous, same way as 0.51
    //   0.31  katie0676  7.6-9.2s    shifting about on one hold    not real
    //
    // So the two ends are clear and the middle is not, and the bar at a half
    // sits inside the unclear part with one event judged real underneath it.
    // That is weak evidence the bar is a little high and not enough to move
    // it on: two clear labels and two ambiguous ones cannot locate a line.
    //
    // A guess about why the middle is unreadable, and its refutation, because
    // the guess is the sort of thing that otherwise gets left in a comment
    // and believed.
    //
    // The guess: a centre of mass can return while the body arrives in a
    // different shape, so "ended where it began" would be true of the point
    // being tracked and not of the climber, and that would be what muddies
    // the middle. It is measurable. Taking every joint relative to the hips,
    // so the question is the shape the body is in rather than where it is on
    // the wall, and comparing the start of each excursion with its end, in
    // torso lengths averaged over twelve joints:
    //
    //   0.55 real       0.74        0.51 ambiguous  0.63
    //   0.46 real       0.81        0.40 ambiguous  0.42
    //   0.31 not real   0.56
    //
    // The two judged real changed shape more than the two judged ambiguous,
    // which is the opposite of the guess. Body-shape return does not separate
    // them, so it is not the explanation and adding it as a condition would
    // be adding a term that carries no signal.
    //
    // What is left is likelier to be the labels. Deciding whether three
    // frames show a climber coming back to where they were is hard, and the
    // two called ambiguous are probably ambiguous to the eye rather than
    // ambiguous in the climbing. That is a reason to want more clips and not
    // a reason to change the measure.
    /// No excursion is allowed to run longer than this, so one long climb does
    /// not collapse into a single "round trip".
    static let maximumSeconds = 8.0

    struct Excursion: Identifiable {
        /// When the body left the place it comes back to, rather than when the
        /// detector started watching.
        let start: Double
        let end: Double
        /// How far the center of mass traveled over it, in torso lengths, all of
        /// which came to nothing.
        ///
        /// Measured from the moment it left the return neighborhood, so the
        /// first fraction of a torso length of the departure is not counted.
        /// That understates a trip slightly and never overstates one, which is
        /// the right way round for a number being shown to someone as a cost.
        let travel: Double

        var id: Double { start }
        var duration: Double { max(0, end - start) }
    }

    struct Reading {
        let excursions: [Excursion]
        /// Every wasted torso length added up.
        let wasted: Double
        /// Everything traveled, wasted or not.
        let total: Double

        var share: Double { total > 0 ? wasted / total : 0 }
        var isEmpty: Bool { excursions.isEmpty }
        var worst: Excursion? { excursions.max { $0.travel < $1.travel } }
    }

    static func read(frames: [PoseFrame]) -> Reading? {
        let usable = frames.filter { $0.com != nil }
        guard usable.count >= 8,
              let torso = MetricsEngine.medianTorso(usable), torso > 0.01
        else { return nil }

        let path = usable.map { $0.com! }
        let times = usable.map(\.time)

        // Cumulative distance, so the travel over any span is one subtraction.
        var cumulative: [Double] = [0]
        for i in 1..<path.count {
            let dx = path[i].x - path[i - 1].x
            let dy = path[i].y - path[i - 1].y
            cumulative.append(cumulative[i - 1] + (dx * dx + dy * dy).squareRoot() / torso)
        }

        func away(_ a: Int, _ b: Int) -> Double {
            let dx = path[b].x - path[a].x, dy = path[b].y - path[a].y
            return (dx * dx + dy * dy).squareRoot() / torso
        }

        var out: [Excursion] = []
        var i = 0
        while i < path.count - 1 {
            // Walk forward until the body has genuinely left this point and
            // then come back to it. The first return after leaving, not the
            // furthest: the furthest swallows the approach and the departure
            // either side and reports a trip that started before it did.
            var reached = 0.0
            var end: Int?
            var j = i + 1
            while j < path.count, times[j] - times[i] <= maximumSeconds {
                let d = away(i, j)
                reached = max(reached, d)
                if reached >= minimumAmplitude && d < returnRadius { end = j; break }
                j += 1
            }
            guard let end else { i += 1; continue }

            // Trim the approach off the front.
            //
            // The walk above starts wherever it happens to be standing, and
            // anything within the return radius of the finish qualifies, so a
            // trip can be reported as beginning several frames before the body
            // actually left. The excursion proper starts at the last moment it
            // was still at the place it comes back to.
            let peak = (i...end).max { away($0, end) < away($1, end) } ?? i
            var start = i
            for s in i...peak where away(s, end) < returnRadius { start = s }

            // The amplitude is how far the body got from the place it comes
            // back to, not how far it got from the trimmed start. Measuring it
            // from the start is circular: trimming moves the start outward
            // along the departure, which shrinks the very number that decides
            // whether the departure counted.
            let travel = cumulative[end] - cumulative[start]
            if travel >= minimumTravel && away(peak, end) >= minimumAmplitude {
                out.append(Excursion(start: times[start], end: times[end], travel: travel))
                i = end                     // carry on from where it got back to
            } else {
                i += 1
            }
        }

        let merged = merge(out)
        return Reading(excursions: merged,
                       wasted: merged.reduce(0) { $0 + $1.travel },
                       total: cumulative.last ?? 0)
    }

    /// Two trips this close together are one trip, reported twice.
    ///
    /// The walk restarts from wherever the last excursion got back to, so a
    /// body that leaves again immediately produces a second entry a fraction of
    /// a second after the first. On screen that is the same timecode listed
    /// twice, which reads as a bug whatever the arithmetic says.
    static let mergeGap = 0.75

    static func merge(_ trips: [Excursion]) -> [Excursion] {
        guard !trips.isEmpty else { return [] }
        var out: [Excursion] = [trips[0]]
        for trip in trips.dropFirst() {
            let last = out[out.count - 1]
            if trip.start - last.end <= mergeGap {
                out[out.count - 1] = Excursion(start: last.start, end: trip.end,
                                               travel: last.travel + trip.travel)
            } else {
                out.append(trip)
            }
        }
        return out
    }

    /// The reading in one sentence, or nil when there is nothing worth saying.
    static func summary(_ r: Reading) -> String? {
        guard !r.isEmpty, r.wasted > 0 else { return nil }
        let trips = r.excursions.count
        let percent = Int((r.share * 100).rounded())
        return String(format: "%d round trip%@ that ended where %@ started, %.1f body lengths of movement in total. That is about %d percent of everything you traveled.",
                      trips, trips == 1 ? "" : "s", trips == 1 ? "it" : "they",
                      r.wasted / 2, percent)
    }

    static let caveat = "A round trip is not necessarily a mistake: sometimes it is the only way to do the move. This says what it cost, not that you were wrong."
}
