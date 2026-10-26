import Foundation
import CoreGraphics

/// Everything in here is arithmetic on a joint time series. No machine learning
/// beyond the pose model itself.
///
/// All of it is beta-agnostic by construction: nothing reads the wall, the holds,
/// or the sequence. It measures how well you executed whatever you chose to do.
enum MetricsEngine {

    /// COM speed below this counts as "still", in torso lengths per second.
    ///
    /// Body-relative, because a normalized unit is a fraction of the frame and
    /// not a length. The same climber filmed from twice as far away moves at
    /// half the speed in image units, and a fixed threshold therefore calls
    /// them still twice as often. On the first real clip Trace was shown, a
    /// climber filling a fifth of the frame, the old absolute 0.035 units per
    /// second counted 28% of the ascent as standing still; the same number
    /// expressed against their own torso counts 11%, which is what a person
    /// watching the clip would say.
    ///
    /// The value is what the old constant worked out to at the scale everything
    /// was tuned against: the fixtures put a 0.20 torso in frame, and
    /// 0.035 / 0.20 is 0.175. So this changes nothing about a climber filmed
    /// the way the synthetic ones were, and fixes every other distance.
    static let stillTorsoPerSecond = 0.175

    /// The threshold in image units for a climber of this torso length.
    static func stillSpeed(torso: Double) -> Double { torso * stillTorsoPerSecond }

    /// What to use when there is no torso to measure against.
    ///
    /// Only a frame with no hips in it lands here, which on a real clip means
    /// the tracker lost the body, and in a test means a fixture built out of
    /// one limb. It is the old absolute constant: not right, but the thing that
    /// was there before, and better than treating a scaleless body as still or
    /// as moving by fiat.
    static let stillSpeedWithoutABody = 0.035

    static func stillSpeed(of frames: [PoseFrame]) -> Double {
        medianTorso(frames).map { $0 > 0.02 ? stillSpeed(torso: $0) : stillSpeedWithoutABody }
            ?? stillSpeedWithoutABody
    }
    /// A still stretch longer than this is a pause worth mentioning.
    private static let pauseSeconds = 0.8
    /// The span stillness is judged over, either side of each frame.
    ///
    /// Frame to frame is too sharp a question to ask of a tracked body. One
    /// frame of jitter, or a small pan of the phone, puts the speed over the
    /// line and ends a pause the climber was still in the middle of. Asked
    /// over a window the question becomes "did the body actually go
    /// anywhere", which is what a pause is. A planted foot is judged the same
    /// way, over `footPlantWindow`, for the same reason.
    static let stillWindow = 0.15
    /// And a pause survives this long over the line before it has ended.
    ///
    /// Without it one frame ends a pause and starts a new one, and neither
    /// half is long enough to report, so a climber who hung still for two
    /// seconds is told they never stopped. Checked against the footage: on
    /// katie0674 she is motionless from 6.0 to 6.9 seconds, same hands, same
    /// feet, same hips, and the frame-to-frame detector reported that climb
    /// as nought percent not moving.
    static let stillBreak = 0.12
    /// Wrist speed above this counts as a hand being thrown rather than
    /// adjusted, in torso lengths per second. Body-relative for the same reason
    /// `stillTorsoPerSecond` is, and the same value the old absolute 0.25 came
    /// to at the scale the fixtures are drawn at.
    static let reachTorsoPerSecond = 1.25
    /// A hand has to travel this far to count as having gone to a new hold.
    /// And it has to end up somewhere: this far from where it set off, in torso
    /// lengths.
    static let reachTorsoDistance = 0.25
    /// A hand contact further than this from any apex was not a dynamic move.
    private static let deadpointWindow = 0.6

    /// Net displacement below which a path ratio says nothing, in image units.
    /// Roughly a third of a tracked body length at typical framing.
    /// Net displacement, in torso lengths, below which the path ratio means
    /// nothing. In torso lengths rather than image units, so it does not depend
    /// on how far away the phone was, and set where it is because a climb that
    /// ends two and a half body lengths from where it started is the shortest
    /// one where "further than the straight line" is a fair question.
    static let minimumTravel = 2.5

    /// Everything up to the high point of the climb.
    ///
    /// The clip is not the climb. It keeps running while you top out and sit
    /// there, while you downclimb, and while you drop off and walk away, and
    /// none of that is climbing. Measured over the whole clip a boulder that
    /// finishes near where it started has almost no net displacement, so the
    /// path ratio divides by nearly nothing and reports that the hips traveled
    /// five hundred percent further than the straight line. The descent also
    /// contributes pauses you did not take, foot placements you did not make,
    /// and a round trip the size of the route.
    ///
    /// So the analysis runs on the ascent, and it ends at the high point.
    ///
    /// No tail. Every frame past the top is the body on its way down, and on a
    /// dead straight climb even a third of a second of that puts thirty percent
    /// on the path ratio, which is the number this trim exists to protect.
    ///
    /// Where the top is, and when the body first got there, are both decided
    /// against noise rather than against one sample.
    ///
    /// The lowest single y is whichever frame the tracker misplaced furthest
    /// upward, so the top is taken as a low percentile instead: a handful of
    /// spiked frames cannot move it. The cut is then the first frame within a
    /// tenth of a torso length of that, because anything that close has got
    /// there and the rest is settling.
    ///
    /// A tenth and not a fifth, and the difference is four and a half seconds
    /// of climb0514. Widening it to a fifth was tried, on the argument that
    /// the comment on `reattemptDepth` below measures the settling band at a
    /// fifth of a torso, so a narrower tolerance finds the highest moment of
    /// the milling rather than the first arrival. On climb0514 that moved the
    /// cut from 22.73s to 18.32s and took the round trip at 17.6s with it,
    /// which looked like a fix: she catches the hold tagged Finish at 17.65s
    /// and hangs there.
    ///
    /// She had not finished. Filmed to the end of the clip, she hangs off
    /// that hold with one hand from 17.6s, swinging with her feet cut, brings
    /// her right hand up and matches it at about 22.8s, then downclimbs and
    /// drops to the mat at 25.4s. The four seconds in between are the hardest
    /// part of the climb and the most wasted travel in it, and cutting there
    /// would have thrown away both. The settling band argument is sound and
    /// does not apply to a climber who is still working.
    static let ascentTop = 0.10
    static let topPercentile = 0.02
    /// How far below the high point the body has to drop, and come back from,
    /// before the trim treats it as having gone down mid-attempt rather than
    /// topped out, in torso lengths.
    ///
    /// Measured on six clips: between the first moment the body is near its
    /// peak and the last, the deepest it ever dips is 0.10, 0.10, 0.11, 0.10,
    /// 0.20 and 0.21 torsos. That is matching hands and sitting on the top.
    /// A climber who down-climbs mid-route drops most of the route. This sits
    /// between the two with room on both sides.
    static let reattemptDepth = 0.5

    /// How far the hips have to rise, in torso lengths, before the clip counts
    /// as climbing. A foot stepping onto the first hold lifts them about a
    /// third of a torso; chalking up and reaching for the start holds does not.
    static let groundRise = 0.35
    /// Where the rise is taken to begin: the last frame before the threshold
    /// where the hips were still within this much of their starting level.
    static let riseBegins = 0.08
    /// A lead-in shorter than this is kept, because a clip that opens with the
    /// body already moving loses its first move to any trim.
    static let shortestLeadIn = 0.5

    static func ascent(_ frames: [PoseFrame]) -> [PoseFrame] {
        let usable = frames.filter { $0.com != nil }
        guard usable.count >= 4,
              let torso = medianTorso(usable), torso > 0.01
        else { return frames }
        let frames = afterLeavingTheGround(frames, torso: torso)

        let heights = usable.map { $0.com!.y }.sorted()
        let peak = heights[min(heights.count - 1,
                               Int(Double(heights.count) * topPercentile))]

        // Where the body is near the top of the climb.
        let nearPeak = frames.indices.filter { i in
            frames[i].com.map { ($0.y - peak) / torso <= ascentTop } ?? false
        }
        guard var cut = nearPeak.first else { return frames }

        // Coming back near the top after dropping well below it is a climber
        // who came down mid-attempt and went again, not one who topped out,
        // so the cut moves past it. Milling about at the top does not count:
        // across six clips the deepest the body ever dips between its first
        // and last moment near the peak is a fifth of a torso, while a real
        // down-climb drops most of the route. Without this, a climber who
        // gets high, comes down and climbs back to where they were has the
        // most expensive thing in bouldering cut out of their clip before
        // anything measures it.
        for next in nearPeak.dropFirst() where next > cut {
            var dip = 0.0
            for i in cut...next {
                if let com = frames[i].com { dip = max(dip, (com.y - peak) / torso) }
            }
            if dip > reattemptDepth { cut = next }
        }

        let kept = Array(frames[...cut])
        // Never trim away so much that there is nothing left to read.
        return kept.count >= 4 ? kept : frames
    }

    /// Everything from the moment the body left the ground.
    ///
    /// A clip starts with the climber standing on the mat, chalking up and
    /// putting hands on the start holds, and none of that is climbing either.
    /// Judged over it, the first finding lands at 0:00 and says the hips
    /// wandered on a route that had not begun. The starting level is the
    /// median of the first half second, so one misplaced frame cannot set it,
    /// and the cut is where the rise began rather than where it crossed the
    /// line, so the first move is kept whole.
    static func afterLeavingTheGround(_ frames: [PoseFrame], torso: Double) -> [PoseFrame] {
        guard let t0 = frames.first?.time else { return frames }
        let opening = frames.filter { $0.com != nil && $0.time - t0 <= shortestLeadIn }
            .map { $0.com!.y }.sorted()
        guard opening.count >= 3 else { return frames }
        let ground = opening[opening.count / 2]
        let rise: (PoseFrame) -> Double? = { f in f.com.map { (ground - $0.y) / torso } }

        guard let crossed = frames.firstIndex(where: { (rise($0) ?? 0) >= groundRise })
        else { return frames }
        let began = frames[..<crossed].lastIndex(where: { (rise($0) ?? 0) <= riseBegins }) ?? 0
        guard frames[began].time - t0 >= shortestLeadIn,
              frames.count - began >= 4 else { return frames }
        return Array(frames[began...])
    }

    static func compute(frames all: [PoseFrame]) -> Metrics {
        let frames = ascent(all)
        let tracked = frames.filter { $0.meanConfidence > 0 && $0.com != nil }
        let confidence = frames.isEmpty ? 0 : Double(tracked.count) / Double(frames.count)
        let duration = (frames.last?.time ?? 0) - (frames.first?.time ?? 0)

        let path = tracked.compactMap { $0.com }
        let times = tracked.map { $0.time }

        let length = pathLength(path)
        let straight = (path.first != nil && path.last != nil)
            ? distance(path.first!, path.last!) : 0
        let stops = pauses(path: path, times: times, torso: medianTorso(tracked) ?? 0.2)
        let technique = TechniqueEngine.read(frames: tracked)
        let style = StyleEngine.read(frames: tracked)

        return Metrics(
            entropy: geometricEntropy(path: path, length: length),
            logJerk: logDimensionlessJerk(path: path, times: times, length: length),
            // A traverse ends near where it started, so the straight line is
            // almost nothing and the ratio runs away. Below a few body lengths
            // of net travel the number is not about wandering, it is about the
            // climb not going anywhere, so it is not reported at all.
            pathRatio: netTravel(path, frames: tracked) >= minimumTravel ? length / straight : 0,
            staticElbowAngle: staticElbow(frames: tracked, times: times),
            staticElbowSeconds: staticElbowSeconds(frames: tracked),
            pauseCount: stops.count,
            pauseTotal: stops.reduce(0) { $0 + ($1.end - $1.start) },
            footAdjustments: footAdjustments(frames: tracked),
            comOffsetFromFeet: comOffsetFromFeet(frames: tracked, times: times),
            deadpointOffsets: deadpointOffsets(frames: tracked, times: times),
            comPath: path,
            duration: duration,
            trackingConfidence: confidence,
            bracketedFraction: ForceEngine.bracketedFraction(frames: tracked),
            compressionFraction: ForceEngine.compressionFraction(frames: tracked),
            swingTotal: ForceEngine.swingTotal(frames: tracked),
            moveWaste: MoveEngine.read(frames: tracked)?.waste,
            movingJerk: movingJerk(frames: tracked),
            feetStayedShare: technique.feetStayedShare,
            squareReachShare: technique.squareShare,
            lockOffHeldSeconds: technique.lockOffHeldSeconds,
            elbowsFlaredSeconds: technique.flaredSeconds,
            highStepShare: technique.highStepShare,
            hipsBehindShare: technique.hipsBehindShare,
            dynamicShare: style?.dynamicShare,
            reachTorsos: style?.reachTorsos
        )
    }

    // MARK: - Weight on arms rather than feet
    //
    // How far the center of mass sits sideways of the feet, in torso lengths, while
    // the climber is not moving. Normalizing by torso length is what makes it
    // independent of how far away the phone was.
    //
    // Note this is a projection, so it means different things at different camera
    // angles. Filmed side on, which is what Trace asks for, it reads as hips
    // hanging away from the wall. Filmed front on it reads as a barn door.

    /// How far the centre of mass sits outside the planted feet, per frame, in
    /// hip widths. Nil where nothing is planted or there is no body to scale by.
    ///
    /// The instantaneous reading. Two callers want different things from it:
    /// the resting finding wants the average over rests, and fall advice wants
    /// the moment itself, because a climber coming off is not resting and the
    /// question there is where their weight was when they lost it.
    static func lateralOffsets(frames: [PoseFrame]) -> [Double?] {
        guard let hipWidth = ReachEngine.squareHipWidth(frames), hipWidth > 1e-6 else {
            return Array(repeating: nil, count: frames.count)
        }
        let planted = plantedFeet(frames: frames)
        return frames.indices.map { i in
            guard let com = frames[i].com else { return nil }
            let feet = [JointID.leftAnkle, .rightAnkle]
                .filter { planted[i].contains($0) }
                .compactMap { frames[i].pt($0) }
            guard !feet.isEmpty else { return nil }
            let xs = feet.map { Double($0.x) }
            let lo = xs.min()!, hi = xs.max()!, c = Double(com.x)
            return (c < lo ? lo - c : c > hi ? c - hi : 0) / hipWidth
        }
    }

    /// The mean of those, over whatever frames are asked for.
    static func meanLateralOffset(frames: [PoseFrame], where include: (PoseFrame) -> Bool) -> Double {
        let offsets = lateralOffsets(frames: frames)
        var samples: [Double] = []
        for (i, f) in frames.enumerated() where include(f) {
            if i < offsets.count, let o = offsets[i] { samples.append(o) }
        }
        guard samples.count >= Self.minimumStillSamples else { return 0 }
        return samples.reduce(0, +) / Double(samples.count)
    }

    static func comOffsetFromFeet(frames: [PoseFrame], times: [Double]) -> Double {
        let path = frames.compactMap { $0.com }
        guard path.count == frames.count else { return 0 }

        // Only while actually resting.
        //
        // This measured every frame where the centre of mass was barely moving,
        // which on a climb with no rests in it is not resting: it is the slow
        // part of a move. A previous attempt fixed the sentence rather than the
        // measurement, so the app went on saying "Resting, your weight sat..."
        // about climbers who never rested.
        //
        // It matters because outside a rest the answer is always yes. A climber
        // is on one foot for much of any climb, so their weight is outside their
        // feet nearly all of the time and their hands are holding it: on the
        // real clip that is ninety percent of still frames. What the coaching
        // means is the rest you took without getting your weight over your feet,
        // where standing up would have cost nothing.
        let torso = medianTorso(frames) ?? 0.2
        let rests = pauses(path: path, times: times, torso: torso)
        guard !rests.isEmpty else { return 0 }

        return meanLateralOffset(frames: frames) { f in
            rests.contains { f.time >= $0.start && f.time <= $0.end }
        }
    }

    /// Frames of near-stillness needed before the offset is reported at all.
    /// Roughly half a second at thirty frames a second.
    static let minimumStillSamples = 15

    /// Midpoint of whichever ankles are visible.
    static func baseOfSupport(_ f: PoseFrame) -> Double? {
        let ankles = [f.pt(.leftAnkle), f.pt(.rightAnkle)].compactMap { $0 }
        guard !ankles.isEmpty else { return nil }
        return ankles.reduce(0.0) { $0 + Double($1.x) } / Double(ankles.count)
    }

    /// The base of support, per frame, made of the feet that are actually on
    /// something.
    ///
    /// A body is held up by the feet that are on holds. `baseOfSupport` above
    /// averages whichever ankles the tracker can see, planted or not, so a foot
    /// hanging in space drags the base across with it and the climber is told
    /// their weight is somewhere it is not: on the first real clip it reported
    /// the centre of mass sitting 1.17 torso lengths to the side of "the feet",
    /// a position nobody was in, because one foot was off the wall and swinging.
    ///
    /// Planted means the same thing it means to `footAdjustmentTimes`: the ankle
    /// stayed inside `footPlantRadius` across `footPlantWindow` either side. Nil
    /// for a frame where neither foot is on anything, which is not a frame with
    /// a base of support in it at all.
    static func plantedBase(frames: [PoseFrame]) -> [Double?] {
        let planted = plantedFeet(frames: frames)
        return frames.indices.map { i in
            var xs: [Double] = []
            for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
                if planted[i].contains(ankle), let p = frames[i].pt(ankle) { xs.append(Double(p.x)) }
            }
            guard !xs.isEmpty else { return nil }
            return xs.reduce(0, +) / Double(xs.count)
        }
    }

    /// Which feet are on something, per frame.
    ///
    /// The same plant test `footAdjustmentTimes` uses, exposed on its own
    /// because which foot is on a hold is the question behind a flag: a flag is
    /// one foot planted and the other held deliberately in the air, and the only
    /// leg position that can be named without knowing where the holds are.
    static func plantedFeet(frames: [PoseFrame]) -> [Set<JointID>] {
        guard let torso = medianTorso(frames), torso > 0.01 else {
            return Array(repeating: [], count: frames.count)
        }
        var planted: [JointID: [Bool]] = [:]
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            var flags = [Bool](repeating: false, count: frames.count)
            // Indices where this ankle is visible, with their times.
            let seen = frames.enumerated().compactMap { i, f -> (Int, Double, CGPoint)? in
                f.pt(ankle).map { (i, f.time, $0) }
            }
            var lo = 0, hi = 0
            for k in seen.indices {
                while lo < k && seen[k].1 - seen[lo].1 > Self.footPlantWindow { lo += 1 }
                while hi < seen.count - 1 && seen[hi + 1].1 - seen[k].1 <= Self.footPlantWindow {
                    hi += 1
                }
                var worst = 0.0
                for j in lo...hi { worst = max(worst, distance(seen[j].2, seen[k].2)) }
                flags[seen[k].0] = worst / torso <= Self.footPlantRadius
            }
            planted[ankle] = flags
        }

        return frames.indices.map { i in
            var on: Set<JointID> = []
            for ankle in [JointID.leftAnkle, JointID.rightAnkle] where planted[ankle]?[i] == true {
                on.insert(ankle)
            }
            return on
        }
    }

    /// Shoulder midpoint to hip midpoint. The body-scale reference.
    static func torsoLength(_ f: PoseFrame) -> Double? {
        guard let ls = f.pt(.leftShoulder), let rs = f.pt(.rightShoulder),
              let lh = f.pt(.leftHip), let rh = f.pt(.rightHip) else { return nil }
        let shoulders = CGPoint(x: (ls.x + rs.x) / 2, y: (ls.y + rs.y) / 2)
        let hips = CGPoint(x: (lh.x + rh.x) / 2, y: (lh.y + rh.y) / 2)
        return distance(shoulders, hips)
    }

    // MARK: - Deadpoint timing
    //
    // On a dynamic move the body is briefly weightless at the top of its arc. A hand
    // that arrives at that apex catches a hold for free. A hand that arrives early is
    // still driving upward, and one that arrives late is already falling back onto
    // its own arms. Either way you pay for the mistiming.
    //
    // Returned signed, in seconds: negative is early, positive is late.

    /// How long either side of the contact the body's direction is read over.
    /// Long enough to be a direction rather than a frame of tracker noise.
    static let deadpointDirectionWindow = 0.12

    /// One thing filming both of climb0514's dynamic moves turned up, which
    /// counting them did not.
    ///
    /// The second is textbook. Her right wrist decelerates from 4.85 torsos a
    /// second at 8.63 to 0.60 at 8.69 and settles at 8.74, and the film shows
    /// the arm extending from 61 to 179 degrees straight into the purple
    /// hold. A throw and a catch, and its 167ms offset means what it says.
    ///
    /// The first is not. Her left wrist reads slow at 17.83, then moves at up
    /// to 2.87 torsos a second from 17.91 to 18.07, then settles at 18.08,
    /// and the film has her left arm already extended on that hold at 17.75,
    /// dipping to 152 degrees at 17.98 and back to 176 at 18.10. So the
    /// contact at 18.08 is a hand re-settling on a hold it had already
    /// reached, not an arrival, and that move's 417ms offset is part timing
    /// error and part settle.
    ///
    /// The walk-back in `ReachEngine.settles` exists to stop exactly this and
    /// cannot help here: it stops at 18.08 because the wrist genuinely reads
    /// as moving before it. Whether she adjusted on the hold or the tracker
    /// wandered cannot be told from the footage at this size.
    ///
    /// What follows for the numbers: "2 of 2 dynamic moves" is right, both
    /// catches are genuinely before the top of the arc, and the mean of 292ms
    /// a climber is shown is likelier to be high than low. Worth knowing
    /// before anybody tightens `deadpointWindow` or reads the millisecond
    /// figure as precise.
    ///
    /// The obvious fix was then tried and does not work, which is worth
    /// recording so it is not tried again. A hand thrown to a hold crosses a
    /// distance and a hand re-settling where it already is does not, so a
    /// floor on how far the hand came should separate them.
    ///
    /// It does not. Measuring every hand settle on climb0514, the suspect one
    /// at 18.08 came 1.52 torsos with a peak of 10.0 a second and the clean
    /// one at 8.74 came 1.54 torsos with a peak of 10.7. They are the same
    /// event by both measures. The existing floor of 0.25 is nowhere near
    /// either, and no floor separates 1.52 from 1.54.
    ///
    /// Which says the likelier explanation is the one the footage already
    /// suggested: the left wrist's tracked position wanders between 17.9 and
    /// 18.07 while the arm is visibly extended on the hold, so the settle is
    /// detected late. That is tracking quality, not a classification error,
    /// and nothing in this file can fix it.
    ///
    /// One figure from that sweep is worth keeping for when realclimb's
    /// footage turns up: its second dynamic move came 0.31 torsos, just over
    /// the floor, against 0.95 for the first and 1.5 for both of
    /// climb0514's. That is the one to watch first.
    ///
    /// Then a second attempt, which found something better than a fix.
    ///
    /// Speed is not the only way to ask when a hand landed, and it has two
    /// opposite faults: late when the tracked point jitters, early when the
    /// hand decelerates into the hold. Two alternatives were measured. One
    /// asks when the wrist stops spreading about its own short-window median,
    /// which a jittering but stationary point passes and a travelling one
    /// does not. The other takes where the wrist comes to rest and walks back
    /// to the first frame within a tenth of a torso of it.
    ///
    /// On climb0514's suspect contact the three give 18.08, about 17.71, and
    /// 17.98, against an apex at 17.66. That is 417ms, 50ms and 317ms for one
    /// event: a spread about as wide as the measurement. On its clean contact
    /// they give 167ms and 50ms, and on realclimb's second 33ms becomes
    /// -83ms, which crosses zero.
    ///
    /// So the honest statement is not that the figure is biased high. It is
    /// that the landing time of a hand is not determinable from this data to
    /// better than about a hundred milliseconds, and on a noisy contact not
    /// to better than its own size. Nothing was changed, because swapping one
    /// defensible definition for another would move every number without
    /// making any of them more true, and the resting-place version flips a
    /// sign on realclimb.
    ///
    /// What that bears on: the millisecond figure on the results screen is
    /// shown to the nearest whole millisecond and is not that precise. If
    /// anybody wants to act on this, the question is whether to show it at
    /// all rather than which detector to use.
    static func deadpointOffsets(frames: [PoseFrame], times: [Double]) -> [Double] {
        let path = frames.compactMap { $0.com }
        guard path.count > 6, times.count == path.count else { return [] }

        let apexes = verticalApexes(path: path, times: times)
        guard !apexes.isEmpty else { return [] }

        /// Whether the body was still going up when the hand landed.
        ///
        /// The sign used to be the sign of `contact - apex`, and that is not
        /// the same question. `verticalApexes` reports where the rise stops
        /// being fast, not where it stops, so a hand can land after it while
        /// the climber is still travelling upward. On climb0514 both dynamic
        /// moves were reported as caught on the way back down and the centre
        /// of mass is rising through both catches, a fifth and a half of a
        /// second past the apex the offsets were measured from.
        ///
        /// Late means the body was already coming back onto its own arms,
        /// which is what the comment above has always said it means, so it is
        /// read off the body rather than inferred from a threshold.
        func rising(at t: Double) -> Bool? {
            var a = 0, b = times.count - 1
            for (i, u) in times.enumerated() {
                if u <= t - deadpointDirectionWindow { a = i }
                if u >= t + deadpointDirectionWindow { b = i; break }
            }
            guard b > a else { return nil }
            // y grows downward, so a fall in y is a rise on the wall.
            return path[b].y < path[a].y
        }

        guard let torso = medianTorso(frames), torso > 0.02 else { return [] }

        var offsets: [Double] = []
        for wrist in [JointID.leftWrist, JointID.rightWrist] {
            for span in ReachEngine.settles(of: wrist, in: frames, torso: torso) {
                // Timing needs the hand to have been watched.
                //
                // The first attempt here asked that the hand gain height,
                // which would have thrown away a sideways dyno, so it was
                // the wrong question. The right one is whether the throw was
                // seen at all: this finding tells a climber their hand
                // arrived a tenth of a second early, and a span whose middle
                // is missing has its travel inferred across the gap rather
                // than measured.
                //
                // Measured on climb0514: the two throws this finding rests on
                // are tracked in every frame, while a third span counted as a
                // dynamic move, the left hand at 8.61s, is tracked in 15
                // frames of 21 with six missing in a row. Others run at 31
                // and 40 percent. Asked for in full, because a tenth of a
                // second is the whole claim and there is no fraction of a
                // missing hand that makes it safe.
                guard (span.from...span.to).allSatisfy({ frames[$0].pt(wrist) != nil })
                else { continue }
                guard span.to < times.count else { continue }
                let contact = times[span.to]
                guard let apex = apexes.min(by: {
                    abs($0 - contact) < abs($1 - contact)
                }) else { continue }
                // A hand that landed nowhere near an apex was a static move, not a
                // mistimed dynamic one, so it is not evidence either way.
                guard abs(contact - apex) <= deadpointWindow else { continue }
                guard let up = rising(at: contact) else { continue }
                offsets.append(up ? -abs(contact - apex) : abs(contact - apex))
            }
        }
        return offsets
    }

    /// Moments where the center of mass stopped rising. In image coordinates y grows
    /// downward, so rising means a negative vertical velocity.
    ///
    /// An apex is only an apex if something was thrown. The first version of this
    /// tested the sign of the vertical velocity alone, which on real footage fires
    /// on every micro-wobble at 30 frames a second: a thirteen second boulder came
    /// back with most of its frames labeled deadpoint. Three gates fix that.
    ///
    /// The rise has to be fast enough to be a move rather than noise; it has to
    /// have lasted, so that a single jittery frame cannot qualify; and the climber
    /// has to have actually gained height across the launch. A climber standing
    /// still now produces no apexes at all, which is the correct answer.
    static let launchSpeed = 0.12        // image units per second, upward
    static let launchSeconds = 0.10      // how long the rise must hold
    static let launchRise = 0.012        // height actually gained, image units

    static func verticalApexes(path: [CGPoint], times: [Double]) -> [Double] {
        guard path.count > 2, times.count == path.count else { return [] }
        var out: [Double] = []

        // Rising is a *fall* in y, so an upward velocity is negative. Flip it here
        // once so the rest of this reads in the direction a climber thinks in.
        var up = [Double](repeating: 0, count: path.count)
        for i in 1..<path.count {
            let dt = max(times[i] - times[i - 1], 0.0005)
            up[i] = Double(path[i - 1].y - path[i].y) / dt
        }

        var riseStart: Int?
        for i in 1..<path.count {
            if up[i] > Self.launchSpeed {
                if riseStart == nil { riseStart = i }
                continue
            }
            // The rise just ended. Was it a launch, or was it noise?
            guard let start = riseStart else { continue }
            riseStart = nil
            let held = times[i] - times[start]
            let gained = Double(path[start].y - path[i].y)
            guard held >= Self.launchSeconds, gained >= Self.launchRise else { continue }
            out.append(times[i])
        }
        return out
    }

    /// Times at which a hand was thrown somewhere new and then settled.
    ///
    /// One threshold used to decide both halves, so a single throw crossed it
    /// several times and was reported as several reaches: thirty-six of them in
    /// a thirty-second climb containing nine, six inside half a second of each
    /// other. That inflated the deadpoint count and made per-move readings
    /// meaningless. `ReachEngine` owns the definition now, with a launch speed,
    /// a lower settle speed, and a settle that has to hold, so the app has one
    /// idea of what a hand move is rather than two.
    static func handContacts(frames: [PoseFrame], times: [Double], joint: JointID) -> [Double] {
        guard let torso = medianTorso(frames), torso > 0.02 else { return [] }
        return ReachEngine.settles(of: joint, in: frames, torso: torso)
            .compactMap { $0.to < times.count ? times[$0.to] : nil }
    }

    // MARK: - Geometric entropy
    //
    // H = ln(2L / C), where L is the length of the COM path and C is the perimeter
    // of its convex hull. The established climbing-specific efficiency measure: it
    // falls as a climber learns a route, and it tracks measured energy cost.

    static func geometricEntropy(path: [CGPoint], length: Double) -> Double {
        guard path.count >= 3, length > 0 else { return 0 }
        let hull = convexHull(path)
        let perimeter = pathLength(hull + [hull.first].compactMap { $0 })
        guard perimeter > 0.0001 else { return 0 }
        return log(2 * length / perimeter)
    }

    /// Andrew's monotone chain.
    static func convexHull(_ points: [CGPoint]) -> [CGPoint] {
        guard points.count >= 3 else { return points }
        let sorted = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }

        func cross(_ o: CGPoint, _ a: CGPoint, _ b: CGPoint) -> Double {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        func build(_ pts: [CGPoint]) -> [CGPoint] {
            var out: [CGPoint] = []
            for p in pts {
                while out.count >= 2, cross(out[out.count - 2], out[out.count - 1], p) <= 0 {
                    out.removeLast()
                }
                out.append(p)
            }
            out.removeLast()
            return out
        }
        return build(sorted) + build(sorted.reversed())
    }

    // MARK: - Smoothness
    //
    // Log dimensionless jerk. Third derivative of COM position, normalized by
    // duration and path length so clips of different lengths compare. Lower is
    // smoother. Comparable within one capture setup, not across setups.

    /// Log dimensionless jerk, computed on a path resampled to a fixed rate.
    ///
    /// Jerk is a third derivative, so finite differencing multiplies the tracker's
    /// own noise by roughly one over the frame interval cubed. Left at the
    /// capture rate, the same climb filmed at 60fps scores very differently from
    /// one filmed at 30, and the difference is all noise. Resampling first is
    /// what makes two of your own attempts comparable at all.
    ///
    /// The number that comes out is still dominated by the noise floor rather
    /// than by you, which is why nothing in the app judges it against a fixed
    /// threshold. It is only ever compared against your own other attempts.
    static let jerkRate = 30.0

    static func logDimensionlessJerk(path: [CGPoint], times: [Double], length: Double) -> Double {
        guard path.count > 6, length > 0.001, times.count == path.count else { return 0 }
        let T = times.last! - times.first!
        guard T > 0.3 else { return 0 }

        let series = resample(path: path, times: times, rate: Self.jerkRate)
        guard series.count > 6 else { return 0 }
        let dt = 1.0 / Self.jerkRate

        func derive(_ s: [CGPoint]) -> [CGPoint] {
            guard s.count > 1 else { return [] }
            return (1..<s.count).map {
                CGPoint(x: (s[$0].x - s[$0 - 1].x) / dt, y: (s[$0].y - s[$0 - 1].y) / dt)
            }
        }
        let jerk = derive(derive(derive(series)))
        guard !jerk.isEmpty else { return 0 }

        let integral = jerk.reduce(0.0) { $0 + ($1.x * $1.x + $1.y * $1.y) * dt }
        guard integral > 0 else { return 0 }

        let dimensionless = pow(T, 5) / (length * length) * integral
        return log(max(dimensionless, 1e-9))
    }

    /// Smoothness measured one move at a time.
    ///
    /// Log dimensionless jerk multiplies the jerk integral by the fifth power
    /// of the duration and divides by the square of the path length. A rest
    /// adds to the duration and nothing to the length, so the same movement
    /// with a pause dropped into the middle of it scored as far rougher than
    /// the same movement without one. Trace then raised two findings off one
    /// behaviour: start-stop movement, because the number was high, and
    /// reading the route while hanging on it, because of the rest that made it
    /// high. One flaw, counted twice, and the second count was an artefact of
    /// the formula.
    ///
    /// The measure was built for a single discrete movement, so it is applied
    /// to single movements: each of the moves Trace already splits the climb
    /// into, with the middle value taken. Cutting at the rests instead was not
    /// enough, because a rest then splits one long span into two short ones and
    /// the measure is sensitive to duration in exactly that way. The move is
    /// the only unit that stays the same size whether somebody rested or not.
    ///
    /// Nil when there were too few moves to read, which is not the same as a
    /// climb that flowed.
    static func movingJerk(frames: [PoseFrame]) -> Double? {
        guard let reading = MoveEngine.read(frames: frames) else { return nil }
        let usable = frames.filter { $0.com != nil }
        var values: [Double] = []
        for move in reading.moves {
            let slice = usable.filter { $0.time >= move.start && $0.time <= move.end }
            let path = slice.compactMap { $0.com }
            guard path.count > 6 else { continue }
            let value = logDimensionlessJerk(path: path, times: slice.map(\.time),
                                             length: pathLength(path))
            // Zero is the guard inside that function saying the move was too
            // short to read, not a perfectly smooth one.
            if value != 0 { values.append(value) }
        }
        guard values.count >= 3 else { return nil }
        let sorted = values.sorted()
        return sorted[sorted.count / 2]
    }

    /// Linear resampling of a path onto an even grid.
    static func resample(path: [CGPoint], times: [Double], rate: Double) -> [CGPoint] {
        guard path.count > 1, times.count == path.count, rate > 0 else { return path }
        let start = times.first!, end = times.last!
        guard end > start else { return path }

        let count = Int(((end - start) * rate).rounded()) + 1
        guard count > 1, count < 100_000 else { return path }

        var out: [CGPoint] = []
        out.reserveCapacity(count)
        var j = 0
        for i in 0..<count {
            let t = start + Double(i) / rate
            while j < times.count - 2 && times[j + 1] < t { j += 1 }
            let t0 = times[j], t1 = times[j + 1]
            let span = t1 - t0
            let u = span > 0 ? min(max((t - t0) / span, 0), 1) : 0
            out.append(CGPoint(x: path[j].x + (path[j + 1].x - path[j].x) * u,
                               y: path[j].y + (path[j + 1].y - path[j].y) * u))
        }
        return out
    }

    // MARK: - Bent arms while static
    //
    // The most common and most expensive leak. Biceps holding a load the skeleton
    // would hold for free. Only counted while the COM is near-still, because a bent
    // arm mid-pull is just pulling.

    /// Mean elbow angle across the frames given, with no stillness gate.
    ///
    /// `staticElbow` only looks at frames where the center of mass was near
    /// still, which is right for the leak but wrong for a window around a fall:
    /// during a fall nobody is still, and gating on it would return the default
    /// of 180 and read as perfectly straight arms.
    static func meanElbow(frames: [PoseFrame]) -> Double? {
        var angles: [Double] = []
        for frame in frames {
            for side in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                         (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                guard let sh = frame.pt(side.0), let e = frame.pt(side.1), let w = frame.pt(side.2)
                else { continue }
                angles.append(angle(at: e, from: sh, to: w))
            }
        }
        guard !angles.isEmpty else { return nil }
        return angles.reduce(0, +) / Double(angles.count)
    }

    /// How much longer than itself a limb may appear before the frame is a
    /// tracking failure rather than a pose. A rigid segment projected onto a
    /// picture can only ever be shorter than it really is, never longer, so
    /// anything past its own observed maximum is a joint in the wrong place.
    /// A little headroom for the fact that the maximum is itself a sample.
    static let limbMayGrow = 1.15
    /// And how far it may shrink before the angle it makes is meaningless. An
    /// arm pointing at the camera projects to almost nothing, and the elbow
    /// angle read off those few pixels is noise with a number on it.
    static let limbMayShrink = 0.45

    /// Each limb segment's true length, estimated as the longest it is seen.
    ///
    /// The ninetieth percentile rather than the maximum, because the maximum
    /// is whichever frame the tracker got most wrong in the generous
    /// direction, and that is the thing being guarded against.
    static func limbLengths(_ frames: [PoseFrame]) -> [JointID: Double] {
        var out: [JointID: Double] = [:]
        for (from, to) in [(JointID.leftShoulder, JointID.leftElbow), (JointID.leftElbow, JointID.leftWrist),
                           (JointID.rightShoulder, JointID.rightElbow), (JointID.rightElbow, JointID.rightWrist)] {
            var seen: [Double] = []
            for f in frames {
                guard let a = f.pt(from), let b = f.pt(to) else { continue }
                seen.append(hypot(a.x - b.x, a.y - b.y))
            }
            guard !seen.isEmpty else { continue }
            seen.sort()
            out[to] = seen[min(seen.count - 1, Int(Double(seen.count - 1) * 0.9))]
        }
        return out
    }

    /// Whether an arm in this frame is a shape an arm can be.
    ///
    /// Measured on five clips of real climbing, between one and eight per cent
    /// of still-frame arm readings fail this: a forearm that projects half as
    /// long again as that same forearm ever does, which is a wrist the tracker
    /// has put somewhere the wrist is not. They were being averaged into the
    /// bent-arm reading along with the good ones.
    static func armIsRigid(_ f: PoseFrame, shoulder: JointID, elbow: JointID, wrist: JointID,
                           lengths: [JointID: Double]) -> Bool {
        guard let s = f.pt(shoulder), let e = f.pt(elbow), let w = f.pt(wrist),
              let upper = lengths[elbow], let fore = lengths[wrist], upper > 0, fore > 0
        else { return false }
        let u = hypot(s.x - e.x, s.y - e.y), v = hypot(e.x - w.x, e.y - w.y)
        return u <= upper * limbMayGrow && u >= upper * limbMayShrink
            && v <= fore * limbMayGrow && v >= fore * limbMayShrink
    }

    /// An elbow reading below this is the tracker, not an arm: the joint cannot
    /// close further than about this, and a wrist that appears folded back to
    /// its own shoulder has been put there by a failed detection. Seven percent
    /// of the still-frame readings on the real climb are below it.
    static let plausibleElbow = 35.0

    /// The angle of the arm that is holding the weight, while the climber is
    /// still.
    ///
    /// The straighter of the two arms, per frame, rather than the average of
    /// both. "Keep your arms straight" is advice about the arm you are hanging
    /// from: a straight arm carries the load on bone, a bent one on muscle. At
    /// almost any moment of real climbing one arm is doing that and the other is
    /// bent because it is reaching, adjusting or about to move, and the mean of
    /// the two describes neither. On the real climb the still-frame readings are
    /// bimodal exactly as that predicts, a quarter of them below 51 degrees and
    /// a quarter above 145, averaging to 101, which is not a position anybody
    /// was in.
    /// The angle of the arm that is holding the climber up, in one frame: the
    /// straighter of the two, read only from arms whose segments came out the
    /// length they are elsewhere in the clip, and only when the reading is
    /// physically possible.
    ///
    /// Shared, because it was not. `staticElbow` averaged this and
    /// `FindingEngine.worstStaticElbowWindow` scored the mean of both arms
    /// with no rigidity filter, so the window a climber was told to look at
    /// was the worst moment of a different measurement from the one the
    /// sentence quoted. On katie0673 that sentence would have said a hundred
    /// and fifty degrees, which is nearly straight, while pointing at a
    /// stretch where this reads eighty.
    static func holdingElbow(_ f: PoseFrame, lengths: [JointID: Double]) -> Double? {
        var arms: [Double] = []
        for side in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                     (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
            guard let s = f.pt(side.0), let e = f.pt(side.1), let w = f.pt(side.2),
                  armIsRigid(f, shoulder: side.0, elbow: side.1, wrist: side.2, lengths: lengths)
            else { continue }
            let a = angle(at: e, from: s, to: w)
            if a >= plausibleElbow { arms.append(a) }
        }
        return arms.max()
    }

    static func staticElbow(frames all: [PoseFrame], times: [Double]) -> Double {
        // Filtered here rather than trusted from the caller. The speed series is
        // built from the frames that have a centre of mass, so indexing it
        // against a list that also contains the ones that do not silently pairs
        // each speed with the wrong frame, and every reading after the first
        // gap is of something else. `compute` happens to pass tracked frames;
        // nothing made that a requirement until now.
        let frames = all.filter { $0.com != nil }
        // Windowed, which is what every other reading of stillness in Trace
        // means by it. Frame to frame, a body in the middle of a move dips
        // under the bar for a frame whenever the speed series happens to
        // flatten, and the angle recorded for that frame is a mid-move angle:
        // the average came out of frames the climber was moving through. It
        // read arms as more bent than they were, by ten degrees on katie0674,
        // which is the clip where that component is the largest part of the
        // grade. The card also printed the two readings a row apart, an angle
        // "while still" above a share of the climb "not moving", measured two
        // different ways.
        let speeds = windowedSpeed(path: frames.compactMap { $0.com },
                                   times: frames.map(\.time), half: stillWindow)
        let still = stillSpeed(of: frames)
        let lengths = limbLengths(frames)
        var angles: [Double] = []

        for (i, frame) in frames.enumerated() {
            guard i < speeds.count, speeds[i] < still else { continue }
            if let holding = holdingElbow(frame, lengths: lengths) { angles.append(holding) }
        }
        guard !angles.isEmpty else { return 180 }
        return angles.reduce(0, +) / Double(angles.count)
    }

    /// How long the frames behind `staticElbow` cover, in seconds.
    ///
    /// The same test, so the two numbers are always about the same frames:
    /// a duration measured by one definition of still beside an angle
    /// measured by another is the bug this pair was separated out to stop.
    static func staticElbowSeconds(frames all: [PoseFrame]) -> Double {
        let frames = all.filter { $0.com != nil }
        guard frames.count > 2 else { return 0 }
        let times = frames.map(\.time)
        let speeds = windowedSpeed(path: frames.compactMap { $0.com },
                                   times: times, half: stillWindow)
        let still = stillSpeed(of: frames)
        let lengths = limbLengths(frames)
        var n = 0
        for (i, frame) in frames.enumerated() {
            guard i < speeds.count, speeds[i] < still,
                  holdingElbow(frame, lengths: lengths) != nil else { continue }
            n += 1
        }
        let span = (times.last ?? 0) - (times.first ?? 0)
        guard span > 0, frames.count > 1 else { return 0 }
        return Double(n) * span / Double(frames.count - 1)
    }

    // MARK: - Pauses

    struct Pause { var start: Double; var end: Double }

    /// `torso` is the climber's torso length in image units, so "still" means
    /// the same thing however far away the phone was.
    static func pauses(path: [CGPoint], times: [Double], torso: Double) -> [Pause] {
        let speeds = windowedSpeed(path: path, times: times, half: stillWindow)
        let still = stillSpeed(torso: torso)
        var out: [Pause] = []
        var runStart: Double?
        /// When the body first went over the line, while still inside what
        /// might turn out to be one pause. The pause ends where this began,
        /// not where the tolerance ran out.
        var brokeAt: Double?

        for (i, s) in speeds.enumerated() {
            let t = i < times.count ? times[i] : 0
            if s < still {
                if runStart == nil { runStart = t }
                brokeAt = nil
            } else if let start = runStart {
                let broke = brokeAt ?? t
                brokeAt = broke
                if t - broke > stillBreak {
                    if broke - start >= pauseSeconds { out.append(Pause(start: start, end: broke)) }
                    runStart = nil
                    brokeAt = nil
                }
            }
        }
        // Whatever was still running at the end, ended at the last moment it
        // was still rather than at the last frame of the clip.
        if let start = runStart, let last = brokeAt ?? times.last, last - start >= pauseSeconds {
            out.append(Pause(start: start, end: last))
        }
        return out
    }

    /// How fast the body went, measured over a span either side of each frame
    /// rather than from one frame to the next.
    static func windowedSpeed(path: [CGPoint], times: [Double], half: Double) -> [Double] {
        guard path.count > 1, times.count == path.count else { return [] }
        return times.indices.map { i in
            var a = i, b = i
            while a > 0, times[i] - times[a] < half { a -= 1 }
            while b < times.count - 1, times[b] - times[i] < half { b += 1 }
            let dt = max(times[b] - times[a], 0.0005)
            return distance(path[b], path[a]) / dt
        }
    }

    // MARK: - Foot precision
    //
    // A foot that lands, shifts, and lands again near where it was. High counts
    // mean you are not looking at your feet.
    //
    // The first version of this counted 41 adjustments in a thirteen second
    // boulder, which is three a second, and it was counting the tracker rather
    // than the climber. Three things were wrong with it. It compared a raw
    // frame-to-frame distance against a fixed number, so a climber filmed twice
    // as far away was judged twice as sensitively. It had a single threshold, so
    // ankle jitter sitting right on that threshold toggled the state on every
    // frame. And it never checked how far the foot actually went, so a genuine
    // move to a new hold counted the same as a two centimetre shuffle.
    //
    // This version fixes all three: every distance is in torso lengths, moving
    // and settled have separate thresholds with a gap between them, and an
    // excursion only counts when the foot came back down near where it started.

    /// How far an ankle may wander over `footPlantWindow` and still count as
    /// planted, in torso lengths. Wider than the tracker's jitter, narrower
    /// than any real movement.
    ///
    static let footPlantRadius = 0.12

    /// How far an ankle may wander over `footPlantWindow` and still count as
    /// having settled in one spot, for the purpose of finding placements.
    ///
    /// Wider than `footPlantRadius`, and separate from it because the two
    /// answer different questions. "Is this foot bearing weight right now"
    /// has to exclude a foot swinging through the air, and a swinging foot is
    /// momentarily slow at each end of its swing. "Did this foot stay in one
    /// place for a while" is asked over a window and has to tolerate the
    /// tracker, which is noisier than the question.
    ///
    /// It was a tenth, set against fixtures that had been cut to about ten
    /// frames a second. The tracker reads every frame of the clip, so on a
    /// phone it sees about sixty, and at that rate a tracked ankle moves a
    /// fiftieth of a torso between neighbouring frames at the median and a
    /// twelfth at the ninetieth percentile, with sixteen frames inside a plant
    /// window. A tenth of a torso is under that, so a foot that never left its
    /// hold stopped reading as planted and the repositionings vanished.
    ///
    /// Swept against footage. Seven repositionings on katie0676 were pulled
    /// out of the clip and checked one at a time, every one of them a foot
    /// settling, lifting and settling elsewhere. At a tenth the detector finds
    /// two of them, at a fifth it finds five, and past a fifth the recall
    /// stops improving while the count keeps climbing. So a fifth.
    ///
    /// Precision was then measured the same way rather than left open. All
    /// eleven repositionings this finds on katie0676 were cut out of the clip
    /// and looked at, each as the foot settled on the first spot and settled
    /// again on the second. Ten are plainly a foot moving somewhere else. One,
    /// at 15.72 seconds and a quarter of a torso, is too small to tell apart
    /// by eye at the size the foot occupies in that frame, so it is neither
    /// confirmed nor refuted.
    ///
    /// What the pictures do show is that six of the eleven are the same foot
    /// fidgeting on one volume inside four seconds near the top of the climb.
    /// Every one is a real reposition and the count is honest, but a climber
    /// reading "eleven" is being told about eleven faults where a coach
    /// watching would have seen three or four pieces of fidgeting. The
    /// severity is that count over the hand moves, so the clustering inflates
    /// it. That is a question about the unit rather than about the detector,
    /// and it is left as found rather than guessed at here.
    static let footSettleRadius = 0.20
    /// The span the wandering is measured over, either side of each frame.
    static let footPlantWindow = 0.15
    /// And how often it is sampled inside that span.
    ///
    /// A fixed cadence rather than whatever frames happen to fall in the
    /// window. The test takes the worst distance from the middle of the
    /// window to anything inside it, and a maximum over more samples of the
    /// same stretch of time can only grow, so the same foot filmed faster
    /// read as less planted.
    ///
    /// Measured by tracking the same four videos again at full rate: the
    /// share of the climb the feet were settled for fell from 69, 69, 31 and
    /// 31 percent to 64, 65, 13 and 19. The fixtures had been decimated to
    /// about ten frames a second while the tracker produces about sixty, so
    /// every reading about the feet had been taken at a sixth of the rate
    /// the app actually runs at, and this was invisible.
    static let footPlantProbe = 0.05
    /// How long the foot has to stay planted before it counts as placed.
    static let footSettleSeconds = 0.15
    /// A hop longer than this, in torso lengths, went to a new hold.
    ///
    /// This was 0.9 and carried no measurement while the line below it did.
    /// Measuring it took two passes, and the first one was wrong in a way
    /// worth recording, because it was wrong in the usual way.
    ///
    /// First pass: every foot move between two settled placements across the
    /// five clips with footage, fifty of them. The twenty-five under 0.9 ran
    /// 0.21 to 0.79 torsos and the twenty-five over it started at 0.96, so the
    /// line sat in the widest gap in the range. The moves nearest it were
    /// filmed and two of them were plainly moves to a new hold, but neither
    /// survived the anchor merge, and of the moves actually counted the
    /// largest was 0.66. The conclusion drawn was that the line decided no
    /// case here and could stay.
    ///
    /// That conclusion came from films cropped to the whole climber, in which
    /// a foothold is a few pixels. Cropped to the feet instead, the 0.66 move
    /// on katie0676 is her right foot leaving a pink hold and landing on the
    /// blue start hold, and the 0.57 on katie0673 is her left foot leaving one
    /// hold for the cream one above it. Both are counted. So the line was
    /// deciding cases, wrongly, and the first pass missed it by looking at the
    /// climber when the question was about the holds.
    ///
    /// Against the counted moves, the largest verified reposition is the 0.50
    /// on katie0676 where her feet swap left for right on one grey hold, and
    /// the smallest verified move to a new hold is 0.57. A line of 0.55 sits
    /// between them: it drops both false positives, keeps every verified
    /// reposition, and takes climb0514 from four counted to three and
    /// katie0673 from two to one. katie0676 stays at three, because dropping
    /// the one at 4.61 frees the anchor and a move at 8.66 of 0.35 torsos
    /// takes its place. That one is her right foot coming across to match her
    /// left on the same hold, which is a move of a kind, so it is the softest
    /// of the three and the known remaining weakness here.
    static let footAdjustDistance = 0.55
    /// And a hop shorter than this did not go anywhere. `footPlantRadius` is
    /// the distance that defines one spot, so a foot that lifts and lands
    /// inside it has landed where it already was: those are one placement
    /// with a gap in the tracking through the middle, not a foot put down
    /// twice. On five real clips six of the sixteen counted repositions
    /// moved the foot less than this, four of them on one climb.
    static let footAdjustLeast = footSettleRadius
    /// And one that took longer than this was a considered move, not a fidget.
    static let footAdjustSeconds = 2.0

    static func footAdjustments(frames: [PoseFrame]) -> Int {
        footAdjustmentTimes(frames: frames).count
    }

    /// The moments a foot was repositioned, so a finding can point at one.
    ///
    /// Two things have to be told apart from a real reposition, and they pull in
    /// opposite directions. Tracker jitter is small and fast; a foot creeping
    /// along with the body as the climber moves is slow but goes a long way.
    /// Neither a speed test nor a radius test catches both. A speed test calls
    /// jitter movement, and a radius test calls creep a series of placements:
    /// the first version of this returned 41 on a thirteen second boulder, and
    /// the second returned 19.
    ///
    /// So a frame counts as planted only when the ankle stayed inside a small
    /// circle across a window either side of it. Jitter passes that, because it
    /// never leaves the circle. Creep fails it, because given a third of a
    /// second it always does. Runs of planted frames are placements, and two
    /// placements close together in both space and time are a foot put down
    /// twice.
    /// Where a foot settled, in order.
    ///
    /// Runs of planted frames long enough to be a placement, each named by
    /// where the foot actually sat rather than by where it happened to arrive.
    ///
    /// One definition, because a placement has to mean the same thing to the
    /// engine that counts repositionings and the engine that counts steps.
    /// Those two are the same pairs of placements split at
    /// `footAdjustDistance`, and they used to be built from two different
    /// plant tests, so the split was not a split of one thing: on katie0676
    /// this test finds four steps to new holds and the technique engine's own
    /// test found none, which is why nothing keyed to a step had ever fired.
    /// The same, with the radius overridden, so it can be swept against the
    /// repositionings that were checked against the footage.
    static func placementsForTesting(of ankle: JointID, in frames: [PoseFrame],
                                     torso: Double, radius: Double)
        -> [(start: Double, end: Double, at: CGPoint)] {
        placements(of: ankle, in: frames, torso: torso, radius: radius)
    }

    static func footAdjustmentTimesForTesting(frames: [PoseFrame], radius: Double) -> [Double] {
        guard let torso = medianTorso(frames), torso > 0.01 else { return [] }
        var out: [Double] = []
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let places = placements(of: ankle, in: frames, torso: torso, radius: radius)
            guard places.count > 1 else { continue }
            for k in 1..<places.count {
                let from = places[k - 1], to = places[k]
                let moved = distance(from.at, to.at) / torso
                // Coupled, the way the shipping pair is: the radius is what
                // defines one spot, so it is also the shortest hop that counts.
                if moved >= radius && moved < Self.footAdjustDistance
                    && to.start - from.end < Self.footAdjustSeconds { out.append(to.start) }
            }
        }
        return out.sorted()
    }

    static func placements(of ankle: JointID, in frames: [PoseFrame], torso: Double,
                           radius: Double = Self.footSettleRadius)
        -> [(start: Double, end: Double, at: CGPoint)] {
        let series: [(t: Double, p: CGPoint)] = frames.compactMap {
            guard let p = $0.pt(ankle) else { return nil }
            return (t: $0.time, p: p)
        }
        guard series.count > 4, torso > 0.01 else { return [] }

        // The probe offsets, fixed so the count does not depend on the rate.
        let steps = max(1, Int((Self.footPlantWindow / Self.footPlantProbe).rounded()))
        let offsets = (-steps...steps).map { Double($0) * Self.footPlantProbe }

        var planted = [Bool](repeating: false, count: series.count)
        var cursor = 0
        for i in series.indices {
            var worst = 0.0
            for d in offsets {
                let want = series[i].t + d
                // Walk to the nearest sample to that moment. The series is in
                // order, so the cursor only ever moves forward over a frame.
                var k = min(max(cursor, 0), series.count - 1)
                while k < series.count - 1, abs(series[k + 1].t - want) < abs(series[k].t - want) { k += 1 }
                while k > 0, abs(series[k - 1].t - want) < abs(series[k].t - want) { k -= 1 }
                if d <= 0 { cursor = k }
                // A probe that lands outside the clip has nothing to say.
                guard abs(series[k].t - want) <= Self.footPlantProbe else { continue }
                worst = max(worst, distance(series[k].p, series[i].p))
            }
            planted[i] = worst / torso <= radius
        }

        var out: [(start: Double, end: Double, at: CGPoint)] = []
        var runStart: Int?
        for i in series.indices {
            if planted[i] {
                if runStart == nil { runStart = i }
            } else if let from = runStart {
                appendPlacement(series, from, i - 1, &out)
                runStart = nil
            }
        }
        if let from = runStart { appendPlacement(series, from, series.count - 1, &out) }
        return out
    }

    static func footAdjustmentTimes(frames: [PoseFrame]) -> [Double] {
        guard let torso = medianTorso(frames), torso > 0.01 else { return [] }
        var out: [Double] = []

        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let placements = placements(of: ankle, in: frames, torso: torso)
            guard placements.count > 1 else { continue }
            // Where the current piece of fidgeting started. While the foot
            // keeps landing within a hold's distance of it, it has not gone
            // anywhere new and this is all still the one episode.
            var anchor: CGPoint?
            for k in 1..<placements.count {
                let from = placements[k - 1], to = placements[k]
                let moved = distance(from.at, to.at) / torso
                let gap = to.start - from.end
                guard moved >= Self.footAdjustLeast && moved < Self.footAdjustDistance
                        && gap < Self.footAdjustSeconds else { continue }
                if let a = anchor, distance(a, to.at) / torso < Self.footAdjustDistance { continue }
                out.append(to.start)
                anchor = to.at
            }
        }
        return out.sorted()
    }

    private static func appendPlacement(_ series: [(t: Double, p: CGPoint)],
                                        _ from: Int, _ to: Int,
                                        _ into: inout [(start: Double, end: Double, at: CGPoint)]) {
        guard to >= from else { return }
        let span = series[to].t - series[from].t
        guard span >= Self.footSettleSeconds else { return }
        // The middle of the run, so a placement is named by where the foot
        // actually sat rather than by where it happened to arrive.
        let mid = series[(from + to) / 2].p
        into.append((series[from].t, series[to].t, mid))
    }

    /// The body scale, taken once for the whole clip. A median rather than a
    /// mean so one badly tracked frame cannot set the ruler.
    /// Straight line start to finish, in torso lengths.
    static func netTravel(_ path: [CGPoint], frames: [PoseFrame]) -> Double {
        guard let a = path.first, let b = path.last,
              let torso = medianTorso(frames), torso > 0.01 else { return 0 }
        return distance(a, b) / torso
    }

    static func medianTorso(_ frames: [PoseFrame]) -> Double? {
        let lengths = frames.compactMap { torsoLength($0) }.sorted()
        guard !lengths.isEmpty else { return nil }
        return lengths[lengths.count / 2]
    }

    // MARK: - Helpers

    static func speedSeries(path: [CGPoint], times: [Double]) -> [Double] {
        guard path.count > 1, times.count == path.count else { return [] }
        var out: [Double] = [0]
        for i in 1..<path.count {
            let dt = max(times[i] - times[i - 1], 0.0005)
            out.append(distance(path[i], path[i - 1]) / dt)
        }
        return out
    }

    static func pathLength(_ p: [CGPoint]) -> Double {
        guard p.count > 1 else { return 0 }
        return (1..<p.count).reduce(0.0) { $0 + distance(p[$1], p[$1 - 1]) }
    }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
        let dx = a.x - b.x, dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }

    /// Interior angle at `vertex`, in degrees.
    static func angle(at vertex: CGPoint, from a: CGPoint, to b: CGPoint) -> Double {
        let v1x = Double(a.x - vertex.x), v1y = Double(a.y - vertex.y)
        let v2x = Double(b.x - vertex.x), v2y = Double(b.y - vertex.y)
        let dot = v1x * v2x + v1y * v2y
        let m1 = (v1x * v1x + v1y * v1y).squareRoot()
        let m2 = (v2x * v2x + v2y * v2y).squareRoot()
        guard m1 > 0, m2 > 0 else { return 180 }
        let cosine: Double = max(-1.0, min(1.0, dot / (m1 * m2)))
        return Foundation.acos(cosine) * 180 / Double.pi
    }
}
