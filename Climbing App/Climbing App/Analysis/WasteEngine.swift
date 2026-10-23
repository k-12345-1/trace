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
/// ## What used not to reach this at all
///
/// Round trips are read over `MetricsEngine.ascent`, which used to keep the
/// clip up to the *first* moment the body came near its high point and drop
/// the rest, because topping out and walking away are not climbing. That is
/// right about the end of a clip and it could not tell the end of a clip from
/// the middle of an attempt. A real climb spliced into climb, down-climb,
/// climb again lost 68 percent of itself to the trim and reported nothing
/// wasted at all: a climber who gets high, comes down and climbs back to
/// where they had been had done the most expensive thing in bouldering and
/// none of it was measured.
///
/// `reattemptDepth` fixes it: the cut moves past a return to the top that
/// follows a real drop. The same spliced clip now keeps 99 percent and
/// reports 31 percent of travel wasted, and all six real clips are unchanged
/// to three decimal places, because on them the body never dips more than a
/// fifth of a torso while it is milling about at the top.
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
    ///
    /// It has never decided anything. Walking every departure-and-return the
    /// search finds across the six clips, forty-two of them: five are kept,
    /// twenty-eight fail both bars, nine fail the amplitude bar alone, and
    /// none fails this one alone. The nine it would have caught had already
    /// travelled 0.8 to 1.3 torsos and were thrown out for not having gone
    /// anywhere. Every call on this footage is made by `minimumAmplitude`.
    ///
    /// It is not redundant in principle. An excursion is trimmed to start
    /// within `returnRadius` of where it ends, so its travel is at least
    /// twice its amplitude less that radius, which at the current bar is 0.55
    /// and leaves room between there and 0.8 for this to bite. It simply
    /// never does here, which is worth knowing in both directions: the
    /// scrutiny belongs on the amplitude bar, and this one is a constant with
    /// no evidence under it that happens to be dormant.
    ///
    /// RoundTripEdgeTests.theTravelBarDecidesNothing pins the dormancy, so if
    /// a clip ever arrives where it does decide, that is a thing somebody is
    /// told about rather than a number quietly starting to matter.
    static let minimumTravel = 0.8
    /// And it has to have actually gone somewhere first.
    ///
    /// Without this, tracker jitter is waste: a still body wobbling by a
    /// fortieth of a torso length, thirty times a second, accumulates several
    /// torso lengths of "travel" over a few seconds and returns to where it
    /// started every other frame. Requiring the excursion to reach some way
    /// from the place it comes back to is what tells a round trip from a
    /// noise floor.
    static let minimumAmplitude = 0.45
    //
    // What this number is worth, measured rather than argued.
    //
    // It used to sit inside the search as well as on the result, and that was
    // a defect rather than an economy. The walk below finds an excursion by
    // going forward until the body has left a point and come back to it, and
    // the test for "has left" was this bar. So the bar decided where an
    // excursion ended, the end decided where the next one began, and a
    // constant meant to drop small trips was silently choosing which trips
    // existed. Sweeping it across the six clips, it was not even monotone: on
    // katie0676 raising it from 0.30 to 0.35 took the reading from three
    // excursions and 28 percent of travel to four and 40 percent, and on
    // katie0674 the single reported window moved from 5.4-7.0s to 7.3-9.0s to
    // 7.1-8.8s as the bar went up. A climber would have been shown a
    // different percentage of their climbing called wasted for no reason they
    // could see.
    //
    // Departure is now tested against returnRadius, which is not a free
    // parameter: to return to a neighbourhood you have to have left it. The
    // walk consumes the span it found whether or not the span is worth
    // reporting, so the bars filter and nothing more. Swept again, every clip
    // is monotone, and the windows hold still: climb0514 reports 17.6-21.3s at
    // every bar from 0.30 to 0.45, and katie0676 reports 4.5-6.1s at every bar
    // from 0.30 to 0.60.
    //
    // Then the value, against the events that have been looked at. Between
    // 0.45 and 0.50 exactly one excursion changes across all six clips:
    // climb0514 at 17.6-21.3s, where the climber leaves a position, drops down
    // and out, and is back in the same place having travelled 2.15 torso
    // lengths for nothing. Those frames were pulled and watched: a try that
    // did not work and a recovery. It reaches 0.46 from the point it returns
    // to. At 0.50 it is missed; at 0.45 it is reported and nothing else on any
    // clip moves. Below 0.45 the next additions are unlabelled, so 0.45 is the
    // highest value that keeps the one excursion in this footage that is both
    // real and verified.
    //
    // Two rules were tried for how the walk carries on after a span it has
    // rejected, because the first attempt lost a lap of a synthetic that is
    // nothing but round trips. Restarting at the furthest point reported the
    // same excursion thirty-five times on climb0514. Restarting a frame later,
    // which is what the code used to do, is what breaks the bars: with it,
    // climb0514 reports 16 percent of travel at a bar of 0.45 and 6 percent of
    // a different window at 0.50, and realclimb wastes more as the bar goes
    // up. So the walk consumes the span either way, and the cost is that an
    // exactly periodic path can drop a lap whose return point lands mid-swing.
    // That understates, which is the right direction for a number shown to a
    // climber as a cost.
    //
    // The labels, from watching each candidate as eight frames under a crop
    // held still across the excursion with the return neighbourhood drawn on
    // it, rather than as three frames each cropped to the climber.
    //
    // These were first taken from an enumeration that used the bar as its own
    // departure test, which is the defect described above, so the candidate
    // set moved whenever the bar did. Re-enumerated with the departure test
    // fixed, the set is stable and the band looks like this:
    //
    //   0.68  katie0676  4.5-6.1s   stands up tall, reaches, comes
    //                               back down into the same crouch   real
    //   0.59  realclimb 21.8-22.8s  no footage
    //   0.46  climb0514 17.6-21.3s  leaves a high position, drops and
    //                               hunts with the feet, returns to
    //                               the same holds                   real
    //   ---- the bar sits here, in an empty gap ----
    //   0.37  katie0676 12.2-14.2s  a weight shift with the hand and
    //                               both feet staying put            not a trip
    //   0.37  realclimb  7.8-9.5s   no footage
    //   0.35  climb0514  5.2-7.2s   the body swinging while she puts
    //                               a high right foot on             not a trip
    //   0.35  katie0673  4.1-5.7s   continuous progress up and right  not a trip
    //   0.35  katie0674, katie0676, realclimb, and 0.34 katie0676: the
    //         same cluster, unwatched
    //
    // So there are two verified excursions above the bar, nothing at all
    // between 0.37 and 0.46, and a cluster below it of which the three
    // watched are a weight shift, a body swing during a real move, and plain
    // upward progress. That is a good deal more than the single event the bar
    // first rested on.
    //
    // Then the question a climber is affected by, which is not which
    // excursions are labelled but what word appears on their screen. The
    // grade at each bar:
    //
    //   climb0514  efficient from 0.35 to 0.45, very efficient at 0.50 and up
    //   katie0676  mixed at 0.35, efficient from 0.40 up
    //   the other four unchanged across the whole range
    //
    // So the bar can sit anywhere from 0.40 to just under 0.50 without
    // changing any climber's grade, and 0.45 is in the middle of that window.
    // That is a better reason for the number than the labelling was.
    //
    // It also says what going too high costs. At 0.50 climb0514 is told very
    // efficient, and climb0514 contains the drop-and-recover at 17.6-21.3s
    // that was filmed and is plainly a failed attempt and a recovery. Telling
    // that climber their climbing was very efficient is the concrete harm the
    // bar is set to avoid.
    //
    // One earlier label was wrong and is worth saying so. climb0514 at
    // 6.2-8.3s was called a high right foot tried and abandoned, and real
    // waste. That window came from the broken enumeration and stopped before
    // the foot landed. The stable window is 5.2-7.2s and the foot is placed
    // inside it: it is the high step the technique finding already reports,
    // not a round trip.
    //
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
        ///
        /// This used to say it understates slightly. It does not. Measured on
        /// a body that does nothing but go out and come back, charged against
        /// everything it travelled: four laps of one and a half torsos come
        /// out at 53 percent, three laps of one torso at 44, and four laps of
        /// differing sizes at 35. Three things take the rest. The trim itself
        /// drops the travel inside the return radius at each end. The walk
        /// consumes each span it finds, so the next search starts where the
        /// last one came back rather than where the next departure begins,
        /// which clips the front off the lap after it. And a lap whose
        /// trimmed travel lands under minimumTravel is dropped whole.
        ///
        /// So a climber who went out and back all day would be told roughly
        /// half of their travel was round trips, not all of it. It understates
        /// and never overstates, which is the right way round for a number
        /// shown to someone as a cost, but the size of it is worth knowing and
        /// WasteTests.aBodyThatOnlyGoesOutAndBackIsChargedAboutHalf pins it.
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

    /// `amplitude` is the bar, which the tests vary so that its only job,
    /// filtering, can be checked to be its only job.
    static func read(frames: [PoseFrame], amplitude: Double = minimumAmplitude,
                     travel minTravel: Double = minimumTravel) -> Reading? {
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
                if reached >= returnRadius && d < returnRadius { end = j; break }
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
            if travel >= minTravel && away(peak, end) >= amplitude {
                out.append(Excursion(start: times[start], end: times[end], travel: travel))
            }
            // Carry on from where it got back to whether or not it was worth
            // reporting. Advancing by one frame instead, on the excursions the
            // filter rejects, is what let the bars reach back into the search
            // and move the windows; see the note on minimumAmplitude.
            i = end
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
