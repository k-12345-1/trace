import Foundation
import CoreGraphics

/// The techniques a coach names that a fifteen-joint pose can actually see.
///
/// ## Where this comes from
///
/// Trace's findings were checked against thirteen technique sources, filed under
/// docs/technique-sources. Most of what those coaches teach falls into two
/// piles: things the existing findings already measure (bent arms, weight off
/// the feet, feet placed twice, hesitation, hanging outside the contacts), and
/// things no pose model can see (which part of the shoe is on the hold, how a
/// hand is gripping, a heel hook). This file is the third pile: faults the
/// coaches name, that the joints do show, that nothing here measured yet.
///
/// - Over-reaching. "We are naturally prone to over-reaching for handholds
///   instead of moving our feet up first" (Gresham, General approach). A reach
///   the arm made while both feet stayed exactly where they were.
/// - Square hips on a reach. "Our default setting is to climb with our hips
///   parallel and our arms bent" (Gresham); "keep one hip pushed up against
///   the wall" (REI). Hips square to the camera at launch and the arm bent at
///   the catch, on the same reach.
/// - Holding a lock-off. "Minimize holding lock-offs for longer than a few
///   seconds" (Gresham, Posture). A bent arm held still on its hold.
/// - Elbows flared. "Chicken-winging is when the elbows stick up high and out
///   from your torso" (Gresham, Posture). An elbow above its shoulder while the
///   hand is below it.
/// - High steps. "Several small steps are nearly always preferable to one big
///   one" (Gresham, Use of the toe). A foot landing near hip height.
///
/// ## What is deliberately not claimed
///
/// None of these can see the wall. A high step onto a rock-over is the move; a
/// gaston puts an elbow out on purpose; a lock-off turning a roof lip is
/// necessary. The thresholds are set so the finding needs a pattern, not one
/// event, and every message says what was measured so the climber can look at
/// the moment and disagree.
enum TechniqueEngine {

    struct Span {
        let start: Double
        let end: Double
        var duration: Double { max(0, end - start) }

        /// The same spans with any overlap counted once.
        ///
        /// Spans are gathered one arm at a time and then pooled, so a moment
        /// with both elbows out arrives twice. Summed, it is two seconds of
        /// a climb that only spent one in that position, and the sentence a
        /// climber reads is about a stretch twice as long as the one they
        /// can watch. Merged first, the seconds are wall clock.
        static func merged(_ spans: [Span]) -> [Span] {
            var out: [Span] = []
            for s in spans.sorted(by: { $0.start < $1.start }) {
                if let last = out.last, s.start <= last.end {
                    out[out.count - 1] = Span(start: last.start, end: max(last.end, s.end))
                } else {
                    out.append(s)
                }
            }
            return out
        }
    }

    /// One foot landing somewhere new.
    struct Step {
        let time: Double
        let ankle: JointID
        /// How far above the other foot it landed, in torso lengths. Nil when
        /// the other foot was not visible.
        let aboveOtherFoot: Double?
        /// How far below the hips it landed, in torso lengths. Negative means
        /// above them.
        let belowHips: Double?
        /// A throw followed within a second and a half. A high foot before a
        /// dynamic move is where the move comes from, not a fault.
        let beforeThrow: Bool

        /// Judged against the hips, not the other foot. A step big enough to
        /// count as a step at all already lands well above the standing foot,
        /// so that comparison flagged every step; "near hip height" is what
        /// the coaches say and what the climber can see.
        var isHigh: Bool {
            guard !beforeThrow, let b = belowHips else { return false }
            return b <= TechniqueEngine.highStepNearHips
        }
    }

    struct Reading {
        /// Reaches that went up, big enough to attribute between body and arm.
        let upwardReaches: [ReachEngine.Reach]
        /// Of those, the ones the arm made with both feet planted throughout.
        let feetStayed: [ReachEngine.Reach]
        /// Reaches where both the hips and the catching elbow could be read.
        let hipJudged: Int
        /// Of those, hips square at launch and the arm bent at the catch.
        let squareAndBent: [ReachEngine.Reach]
        /// Reaches across the body where the hips could be read at both ends.
        let hipsJudgedForLead: Int
        /// Of those, the ones where the hips started on the far side of the
        /// other hand and did not come across while the arm reached.
        let hipsBehind: [ReachEngine.Reach]
        /// Bent arms held still on their hold for longer than a few seconds.
        let lockOffs: [Span]
        /// Elbows held above their shoulder with the hand below.
        let flares: [Span]
        let steps: [Step]

        var highSteps: [Step] { steps.filter(\.isHigh) }

        /// Shares, or nil when there were too few events to make one.
        var feetStayedShare: Double? {
            guard upwardReaches.count >= minimumReaches else { return nil }
            return Double(feetStayed.count) / Double(upwardReaches.count)
        }
        var squareShare: Double? {
            guard hipJudged >= minimumReaches else { return nil }
            return Double(squareAndBent.count) / Double(hipJudged)
        }
        var hipsBehindShare: Double? {
            guard hipsJudgedForLead >= minimumReaches else { return nil }
            return Double(hipsBehind.count) / Double(hipsJudgedForLead)
        }
        var highStepShare: Double? {
            guard steps.count >= minimumSteps else { return nil }
            return Double(highSteps.count) / Double(steps.count)
        }
        var longestLockOff: Span? { lockOffs.max { $0.duration < $1.duration } }
        var lockOffHeldSeconds: Double { longestLockOff?.duration ?? 0 }
        /// The flares as the climber lived them: both arms pooled, overlaps
        /// counted once, so a stretch is a stretch rather than an arm.
        var flareStretches: [Span] { Span.merged(flares) }
        var flaredSeconds: Double { flareStretches.reduce(0) { $0 + $1.duration } }
        var longestFlare: Span? { flareStretches.max { $0.duration < $1.duration } }

        static let empty = Reading(upwardReaches: [], feetStayed: [], hipJudged: 0,
                                   squareAndBent: [], hipsJudgedForLead: 0, hipsBehind: [],
                                   lockOffs: [], flares: [], steps: [])
    }

    // MARK: The judgements

    /// A hand has to gain this much height, in torso lengths, for the reach to
    /// be the kind a foot should have moved for.
    static let upwardRise = 0.4
    /// Below this share the arm made the reach; above it the body did, and
    /// the feet were doing their job whether or not they moved.
    static let armLed = 0.35
    /// A foot has to have landed somewhere new this long before the hand set
    /// off, or during the reach, for the feet to count as having moved.
    static let leadIn = 1.5
    /// Hip width at launch against this climber's widest. Above this they are
    /// square to the camera, which with the phone on the floor facing the wall
    /// means square to the wall.
    static let squareHips = 0.85
    /// And the catching elbow below this is an arm that did the work.
    static let bentCatch = 130.0
    /// A supporting arm below this angle is locked off rather than hanging.
    static let lockOffAngle = 110.0
    /// And the other arm has to be doing something else: reaching, or hanging
    /// straighter than this. Both arms bent and still at once is a bent-arm
    /// rest, which is the bent-arms finding's business; on the first real clip
    /// that shape was reported here as a three second lock-off and it was not
    /// one.
    static let otherArmHanging = 140.0
    /// Held for longer than this and it is a lock-off being held, which is the
    /// thing the coaches say to stop doing. "A few seconds".
    /// Measured against the clips rather than left unexplained next to the
    /// flare, which was broken. This one is not shown to be: the longest
    /// unbroken stretch of a bent arm is 0.3, 1.9, 2.1 and 0.6 seconds on the
    /// four phone clips, genuinely under the bar, and 3.3 seconds on the real
    /// one. That last clears it and still reports no lock-off, because a
    /// lock-off also asks for the hand to be still, and through that stretch
    /// the hand was moving. Holding position is the thing being named, so
    /// that gate is the point of it rather than a fault in it.
    ///
    /// Measured again the way the flare was, which is sharper than the note
    /// above. A bent arm on its own reaches 3.17 seconds on the real clip and
    /// 1.75 on a phone one, both past this bar. A bent arm with the hand still
    /// on its hold, which is what a lock-off is, never passes 0.52 seconds on
    /// any clip or either arm. The bar is not what decides it and would not
    /// decide it at half the value.
    ///
    /// None of which is evidence the number is right for a climber who does
    /// hold one. It is evidence that these six climbs do not contain a held
    /// lock-off, and that the finding is silent for that reason rather than
    /// because it cannot speak.
    static let lockOffHeld = 2.5
    /// How far the elbow has to stand off the straight line from shoulder to
    /// wrist, on the upward side, in torso lengths.
    ///
    /// This used to ask for the elbow above the shoulder and the wrist below
    /// it at the same time. Both halves are ordinary on their own: across
    /// five clips the elbow is above the shoulder in 5 to 56 percent of arm
    /// frames and the wrist below it in 17 to 79. Together they were true in
    /// one arm frame out of three thousand and seventy-eight, because they
    /// are close to opposites: they ask for a forearm folded sharply down
    /// from a raised elbow, which is not what chicken-winging is.
    ///
    /// What a side-on camera can see of elbows out is the elbow standing off
    /// the line between the shoulder and the hand, on the upward side. That
    /// is confounded with simple bentness, because a bent arm always has its
    /// elbow off that line, so a bent arm is required separately and this
    /// asks only which side of the line the elbow went.
    ///
    /// The number sits above the 98th percentile of the elbow offsets on
    /// every clip in the fixtures, chosen to be quiet rather than certain.
    ///
    /// It has since been put against the footage rather than left at that.
    /// Every clip crosses this bar: the elbow gets 0.46 to 0.66 of a torso off
    /// the line on all six, so the geometry does fire on real climbing. What
    /// rejects them is `flareHeld` together with the hand being still.
    ///
    /// By how much, measured with the run rule the detector actually uses:
    /// 0.00, 0.02, 0.10, 0.20 seconds on the four phone clips and climb0514,
    /// and 0.57 on realclimb, against a bar of one second.
    ///
    /// An earlier version of this comment said eight hundredths and that
    /// halving the bar would change nothing. Both were wrong, and wrong for a
    /// reason worth keeping: they were measured before `tolerance` was fixed
    /// from a count of frames to a duration, and that change is worth seven
    /// times at the rate the app tracks. Halving the bar would now make
    /// realclimb fire. A measurement taken through a broken gate is a
    /// measurement of the gate.
    ///
    /// The 0.57 cannot be looked at. realclimb.json is 1,718 frames over 28.6
    /// seconds and climber.mp4, the only video in the fixtures that could be
    /// it, holds 181 frames over 3.0. They are different recordings under
    /// names that suggest otherwise, so no finding on realclimb can be
    /// checked by eye. On the five clips that do have their footage the
    /// longest is 0.20 seconds.
    ///
    /// A caution about pictures, too: a single frame from climb0514 at 17.53
    /// seconds looks exactly like a chicken wing, and the run either side of
    /// it is eight hundredths of a second. Stills lie about held positions.
    ///
    /// Two different things were being treated as one unverified lump here,
    /// and they have now been separated. The geometry below is verified; the
    /// hold above it is not.
    ///
    /// The most elbow-out moment on each of the six clips, by this geometry:
    /// climb0514 0.66 torsos off the line at 17.53s, katie0673 0.55,
    /// katie0676 0.54, realclimb 0.56, katie0672 0.52, katie0674 0.51. Every
    /// clip clears 0.35 comfortably, so this is not a dead threshold that
    /// nothing reaches; it is cleared in passing on every climb in the set.
    ///
    /// The two largest were filmed. On katie0676 at 10.25s her left elbow is
    /// plainly displaced out from the line between her shoulder and her hand
    /// while that hand is on a hold, and on climb0514 at 17.53s both elbows
    /// are winged out before she pulls through to the purple hold. The
    /// measurement reads what it says it reads.
    ///
    /// So the silence is `flareHeld` doing its job rather than the geometry
    /// failing to see anything: these climbers pass through the position and
    /// never sit in it. What is still unverified is the one second itself,
    /// because no clip here contains a held one to set it against. That is
    /// one number now, not three.
    ///
    /// How much the second costs was then measured, because "no held
    /// instance" says nothing about how often the position happens at all.
    /// Counting every continuous stretch that meets the geometry, without the
    /// hand-stillness the finding also wants:
    ///
    ///   climb0514   3 stretches, 0.5% of the climb, longest 0.08s
    ///   katie0672   3 stretches, 1.6%, longest 0.07s
    ///   katie0673   5 stretches, 2.7%, longest 0.15s
    ///   katie0674   7 stretches, 2.6%, longest 0.08s
    ///   katie0676  13 stretches, 6.6%, longest 0.38s
    ///   realclimb  10 stretches, 5.9%, longest 0.60s
    ///
    /// So it happens on every clip and never for long. Nothing comes within
    /// forty percent of the second, which is a stronger statement than the
    /// longest being 0.20: that figure is the geometry together with the hand
    /// being still, and even the geometry alone does not get there.
    ///
    /// It also shows there is real signal the finding discards. katie0676 and
    /// realclimb spend five to seven percent of their climbs with an elbow
    /// out, in a dozen short bursts, against half a percent on climb0514.
    /// Trace says the same nothing to all of them. That is the design working
    /// as intended, since a chicken wing is a thing you sit in, but it is
    /// worth knowing the size of what is being passed over before anybody
    /// decides the second is right.
    static let flareAbove = 0.35
    /// And the arm has to be bent for an elbow to be out rather than reaching.
    static let flareBentBelow = 150.0
    static let flareHeld = 1.0
    /// A foot landing within this of hip height, in torso lengths, is a high
    /// step. A straight standing leg puts the ankle about a torso below the
    /// hips and a knee-height step about half a torso below, so a third of a
    /// torso is past the knee and into the territory the coaches mean.
    static let highStepNearHips = 0.35
    /// A foot has to stay where it landed this long to have landed.
    static let stepSettle = 0.25
    /// And it cannot have come further than this, in torso lengths, in one
    /// step: a leg reaches about a torso and a half. On the real clip the
    /// tracker handed an ankle across to the other leg, a foot move of
    /// four torsos in a third of a second, and it was counted as a step.
    static let longestStep = 2.2
    /// Two feet cannot both land somewhere new within this of each other
    /// while climbing. On the first real clip that pair was the tracker
    /// handing an ankle from one leg to the other, which read as a foot
    /// leaping above the hips, and both landings are dropped rather than
    /// guessed between.
    static let swapWindow = 0.4
    /// An apex this soon after a landing means the foot was placed to throw
    /// from.
    static let throwLead = 1.5
    /// Fewer events than this and a share is not a share.
    static let minimumReaches = 3
    static let minimumSteps = 3
    /// A run may skip this long of frames that fail the test and continue.
    /// One badly tracked frame in three seconds should not split a held
    /// position in two.
    ///
    /// A duration, which is what that sentence always meant, and not a count
    /// of frames, which is what it used to be. Three frames is three tenths
    /// of a second at the ten frames a second the old fixtures were cut to
    /// and four hundredths at the sixty the tracker really produces, so the
    /// tolerance quietly shrank by a factor of seven when the fixtures were
    /// corrected. Found by injecting a three and a half second lock-off into
    /// a real clip: a hundred and ten of its frames passed every clause of
    /// the test and no span formed at all, because ten frames scattered
    /// through it had lost the wrist and each one ended the run.
    static let tolerance = 0.30

    // MARK: Reading

    static func read(frames: [PoseFrame]) -> Reading {
        let usable = frames.filter { $0.com != nil }
        guard usable.count >= 8,
              let torso = MetricsEngine.medianTorso(usable), torso > 0.01
        else { return .empty }

        let steps = steps(in: usable, torso: torso)
        let reaches = ReachEngine.read(frames: usable)?.reaches ?? []

        var upward: [ReachEngine.Reach] = []
        var stayed: [ReachEngine.Reach] = []
        var judged = 0
        var square: [ReachEngine.Reach] = []
        var leadJudged = 0
        var behind: [ReachEngine.Reach] = []
        for r in reaches {
            if let lead = hipsLead(of: r, in: usable, torso: torso) {
                leadJudged += 1
                if lead.behind { behind.append(r) }
            }
            if let rise = rise(of: r, in: usable, torso: torso), rise >= upwardRise {
                upward.append(r)
                if r.share < armLed,
                   !steps.contains(where: { $0.time >= r.start - leadIn && $0.time <= r.end }) {
                    stayed.append(r)
                }
            }
            if let hips = r.hipOpenness, let elbow = r.catchElbow {
                judged += 1
                if hips >= squareHips, elbow < bentCatch { square.append(r) }
            }
        }

        var lockOffs: [Span] = []
        var flares: [Span] = []
        let arms = [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                    (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)]
        let stillByWrist = Dictionary(uniqueKeysWithValues: arms.map {
            ($0.2, stillHand($0.2, in: usable, torso: torso))
        })
        for (k, (shoulder, elbow, wrist)) in arms.enumerated() {
            let still = stillByWrist[wrist]!
            let (oShoulder, oElbow, oWrist) = arms[1 - k]
            let otherStill = stillByWrist[oWrist]!
            lockOffs += spans(in: usable, minimum: lockOffHeld) { i in
                guard still[i],
                      let a = angle(usable[i], shoulder, elbow, wrist),
                      a >= MetricsEngine.plausibleElbow, a < lockOffAngle else { return false }
                // A lock-off, not a rest: the other hand is moving, or the
                // other arm is hanging long.
                //
                // An other hand that is not tracked is unknown, not moving.
                // It used to fall straight through to the line below, which
                // reads "not still" and so called every untracked frame a
                // lock-off. On katie0673 the left wrist is missing in 95 of
                // the 150 frames of the window this finding fired on, and
                // that absence was the whole of the evidence that the hand
                // was doing something. The answer there is that nobody
                // knows, and an unknown is not a finding.
                guard usable[i].pt(oWrist) != nil else { return false }
                if !otherStill[i] { return true }
                // An other arm that cannot be read, or reads as folded past
                // what an arm can do, is unknown rather than bent.
                guard let o = angle(usable[i], oShoulder, oElbow, oWrist),
                      o >= MetricsEngine.plausibleElbow else { return true }
                return o >= otherArmHanging
            }
            flares += spans(in: usable, minimum: flareHeld) { i in
                guard still[i],
                      let s = usable[i].pt(shoulder), let e = usable[i].pt(elbow),
                      let w = usable[i].pt(wrist),
                      let a = angle(usable[i], shoulder, elbow, wrist),
                      a >= MetricsEngine.plausibleElbow, a < flareBentBelow
                else { return false }
                return elbowOffLine(shoulder: s, elbow: e, wrist: w) / torso >= flareAbove
            }
        }

        return Reading(upwardReaches: upward, feetStayed: stayed, hipJudged: judged,
                       squareAndBent: square, hipsJudgedForLead: leadJudged, hipsBehind: behind,
                       lockOffs: lockOffs, flares: flares, steps: steps)
    }

    /// How far the elbow stands off the line from the shoulder to the wrist,
    /// positive when it stands off upward. In the same units as the points.
    static func elbowOffLine(shoulder s: CGPoint, elbow e: CGPoint, wrist w: CGPoint) -> Double {
        let dx = w.x - s.x, dy = w.y - s.y
        let len = max(hypot(dx, dy), 1e-9)
        let off = ((e.x - s.x) * dy - (e.y - s.y) * dx) / len
        // Mirrored for the arm on the other side, so "upward" means the same
        // thing whichever way the hand is from the shoulder.
        return Double(off) * (dx >= 0 ? 1 : -1)
    }

    /// The stillness of a hand, exposed so the flare can be checked against
    /// footage without reaching inside the reading.
    static func handStillnessForTesting(_ wrist: JointID, in frames: [PoseFrame],
                                        torso: Double) -> [Bool] {
        stillHand(wrist, in: frames, torso: torso)
    }

    // MARK: Hips on the reach

    /// A reach counts as across the body when the hold is this far, in
    /// torso lengths, to one side of the other hand.
    static let acrossReach = 0.3
    /// The hips are behind when they sit this far, in torso lengths, on the
    /// far side of the other hand from the hold as the reach sets off.
    static let hipsBehindBy = 0.25
    /// And did not come across: moved toward the hold by less than this
    /// during the reach, in torso lengths.
    static let hipsLeadBy = 0.15

    /// Where the hips were when a reach set off, against the hand that
    /// stayed and the hold the other went to.
    ///
    /// "Move your hips first" is the positioning cue every coach gives for
    /// a long reach: the hand reaches as far as the shoulder, and the
    /// shoulder goes where the hips go. From in front it shows as the hips
    /// shifting toward the hold before or during the reach. A reach made
    /// with the hips still over on the far side of the other hand is one
    /// made longer than it needed to be. Nil when the reach was not
    /// across the body, or the hips and hands could not all be read.
    static func hipsLead(of r: ReachEngine.Reach, in frames: [PoseFrame], torso: Double) -> (behind: Bool, from: Double, toward: Double)? {
        guard let a = frames.min(by: { abs($0.time - r.start) < abs($1.time - r.start) }),
              let b = frames.min(by: { abs($0.time - r.end) < abs($1.time - r.end) }),
              let hipsA = a.com, let hipsB = b.com else { return nil }
        let other: JointID = r.hand == .leftWrist ? .rightWrist : .leftWrist
        guard let otherA = a.pt(other), let target = b.pt(r.hand) else { return nil }
        let across = Double(target.x - otherA.x) / torso
        guard abs(across) >= acrossReach else { return nil }
        let dir: Double = across > 0 ? 1 : -1
        let from = Double(hipsA.x - otherA.x) / torso * dir
        let toward = Double(hipsB.x - hipsA.x) / torso * dir
        return (from < -hipsBehindBy && toward < hipsLeadBy, from, toward)
    }

    // MARK: Feet

    /// Every time a foot landed somewhere new: a planted run, a gap, and a
    /// planted run far enough from the last one to be a different hold. A
    /// landing close to the last one is the foot-precision finding's business,
    /// not this one's, and the two share `MetricsEngine.placements` so that the
    /// split between them is a split of one thing.
    ///
    /// It did not used to. This built its own runs from `plantedFeet` while the
    /// precision finding built its own, and the two disagreed badly: on
    /// katie0676 the precision test sees four steps to new holds and this saw
    /// none, on the real clip six against one. Nothing keyed to a step had ever
    /// fired on any clip because of it, and over-reaching was biased toward
    /// firing, since a reach with a step in it that this engine could not see
    /// reads as a reach the feet sat out.
    static func steps(in frames: [PoseFrame], torso: Double) -> [Step] {
        let apexes = MetricsEngine.verticalApexes(path: frames.compactMap(\.com),
                                                  times: frames.map(\.time))
        func frame(at t: Double) -> PoseFrame? {
            frames.min { abs($0.time - t) < abs($1.time - t) }
        }
        var out: [Step] = []
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let other: JointID = ankle == .leftAnkle ? .rightAnkle : .leftAnkle
            let places = MetricsEngine.placements(of: ankle, in: frames, torso: torso)
            guard places.count > 1 else { continue }
            for k in 1..<places.count {
                let prev = places[k - 1], next = places[k]
                let moved = MetricsEngine.distance(prev.at, next.at) / torso
                guard moved >= MetricsEngine.footAdjustDistance, moved <= longestStep,
                      next.end - next.start >= stepSettle,
                      let f = frame(at: next.start) else { continue }
                let b = next.at
                let above = f.pt(other).map { Double($0.y - b.y) / torso }
                let hips: Double? = {
                    guard let l = f.pt(.leftHip), let r = f.pt(.rightHip) else { return nil }
                    return Double(b.y - (l.y + r.y) / 2) / torso
                }()
                let thrown = apexes.contains { $0 - f.time > 0 && $0 - f.time <= throwLead }
                out.append(Step(time: f.time, ankle: ankle,
                                aboveOtherFoot: above, belowHips: hips,
                                beforeThrow: thrown))
            }
        }
        let sorted = out.sorted { $0.time < $1.time }
        return sorted.filter { step in
            !sorted.contains { $0.ankle != step.ankle && abs($0.time - step.time) <= swapWindow }
        }
    }

    // MARK: Helpers

    /// How much height the hand gained over the reach, in torso lengths.
    private static func rise(of r: ReachEngine.Reach, in frames: [PoseFrame],
                             torso: Double) -> Double? {
        guard let a = frames.first(where: { $0.time >= r.start })?.pt(r.hand),
              let b = frames.last(where: { $0.time <= r.end })?.pt(r.hand) else { return nil }
        return Double(a.y - b.y) / torso
    }

    /// Whether the hand was on something, measured the way the bar it is
    /// compared against was set.
    ///
    /// This used to measure frame to frame, which `ReachEngine.settleSpeed`
    /// is not a bar for, and ReachEngine says so where it is defined: at the
    /// rate the app tracks, a hand that is genuinely sitting on a hold reads
    /// over a torso per second of frame-to-frame jitter, nearly three times
    /// that bar. So the test almost never passed, and over the one clip with
    /// a chicken wing in it, katie0676 from 10.20s, it found 1 still frame
    /// in 75 where a windowed reading finds 13.
    ///
    /// That mattered in both directions. It suppressed the two findings that
    /// need a hand to be still, and it also manufactured the opposite
    /// reading for the *other* hand: a lock-off is only a lock-off if the
    /// other hand is doing something, and a noise-driven "moving" let rests
    /// through as lock-offs.
    ///
    /// `windowedJointSpeeds` returns zero where the joint is not tracked, so
    /// the presence check is what keeps an untracked hand from reading as a
    /// perfectly still one.
    private static func stillHand(_ wrist: JointID, in frames: [PoseFrame],
                                  torso: Double) -> [Bool] {
        let speeds = ReachEngine.windowedJointSpeeds(of: wrist, in: frames,
                                                     times: frames.map(\.time), torso: torso)
        return frames.indices.map { i in
            i < speeds.count && frames[i].pt(wrist) != nil
                && speeds[i] < ReachEngine.settleSpeed
        }
    }

    /// Runs of frames passing `holds`, each at least `minimum` seconds long,
    /// allowing `tolerance` failing frames inside a run.
    static func spans(in frames: [PoseFrame], minimum: Double,
                      holds: (Int) -> Bool) -> [Span] {
        var out: [Span] = []
        var start: Int?
        var lastGood = 0
        func close() {
            if let s = start, frames[lastGood].time - frames[s].time >= minimum {
                out.append(Span(start: frames[s].time, end: frames[lastGood].time))
            }
            start = nil
        }
        for i in frames.indices {
            if holds(i) {
                if start == nil { start = i }
                lastGood = i
            } else if start != nil, frames[i].time - frames[lastGood].time > tolerance {
                close()
            }
        }
        close()
        return out
    }

    private static func angle(_ f: PoseFrame, _ a: JointID, _ b: JointID, _ c: JointID) -> Double? {
        guard let p = f.pt(a), let q = f.pt(b), let s = f.pt(c) else { return nil }
        return MetricsEngine.angle(at: q, from: p, to: s)
    }
}
