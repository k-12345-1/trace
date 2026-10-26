import Foundation

/// Turns metrics into findings, ranked by what they cost.
///
/// Three rules are enforced here rather than left to the copywriting:
///   1. Never name a hold or prescribe a sequence.
///   2. Say nothing when tracking was poor.
///   3. Every finding points at a moment. A finding timed at 0:00 that actually
///      means "somewhere in this clip" is a finding you cannot check, and one
///      you cannot check is one you have to take on faith.
enum FindingEngine {

    /// - Parameter priorJerk: per-move smoothness from this climber's own
    ///   earlier tracked attempts, and only from the ones measured that way.
    ///   Smoothness has no defensible absolute scale, so it is judged against
    ///   their own history or not at all, and a history measured two different
    ///   ways is not a history.
    /// Foot resets per hand move before it is worth mentioning.
    ///
    /// Set where the old absolute threshold of three sat for a short boulder of
    /// about five moves, so a climb of that shape reads as it did and only the
    /// scaling changes.
    static let footResetsPerMove = 0.6
    /// The still elbow angle below which arms count as bent, in degrees.
    static let bentArmsBelow = 135.0
    /// The share of travel between moves, past which it is a detour.
    static let wanderingAbove = 0.28
    /// How long a move takes on real footage, used only to count in moves when
    /// the moves themselves could not be read.
    static let secondsPerMove = 3.0
    /// Dynamic moves before their timing is reported. The real clip had
    /// one, half a second early, and was told it had a costly habit.
    static let minimumDynamicMoves = 2
    /// How far off the apex a climber has to be, on average and in one
    /// direction, before it is a habit rather than the clip's own timing
    /// noise. A frame is thirty three milliseconds at thirty a second, and
    /// where a move starts and ends is the least certain thing a single
    /// camera gives us, so this sits several frames clear of it.
    static let consistentBias = 120.0

    static func findings(from m: Metrics, frames: [PoseFrame],
                         priorJerk: [Double] = []) -> [Finding] {
        guard m.isTrustworthy else { return [] }
        var out: [Finding] = []
        // The whole ascent, as a last resort: from where it starts, not
        // from 0:00, which on the real clip is four seconds of standing on
        // the mat, and was the first thing a climber complained about.
        let begins = frames.first?.time ?? 0
        let whole = (start: begins, end: begins + m.duration)

        // Bent arms while static. The most expensive common leak.
        //
        // Below a hundred and thirty-five, not a hundred and fifty-five.
        // Measured on five clips of the app's own climber, filmed from the
        // floor, a resting arm read about a hundred and fifty degrees in
        // the picture, because an arm reaching forward to the wall is
        // foreshortened from in front. At the old threshold this fired on
        // every clean climb, first, and drowned the rest.
        if m.staticElbowAngle < bentArmsBelow {
            let severity: Severity = m.staticElbowAngle < 90 ? .dominant
                                   : m.staticElbowAngle < 105 ? .costly
                                   : m.staticElbowAngle < 120 ? .moderate : .minor
            let worst = worstStaticElbowWindow(frames: frames) ?? whole
            // Where and over what, the way a coach says it: the angle, then
            // the stretch it was measured across.
            //
            // This used to say "the longest stretch and its length", and the
            // sentence said "while you were still, for 1.1 seconds", and
            // neither is what the number is. `bestWindow` builds its window
            // out of the frames that scored, and a frame only scores if it
            // passed the stillness test, so the window runs from the first
            // such frame to the last and says nothing about what happened
            // between them. Measured across the fixtures, the climber is
            // still for 10 to 47 percent of these windows and the longest
            // unbroken stretch of stillness in any of them is 0.35 seconds,
            // against the one second the sentence was claiming. On realclimb
            // it is 0.05 seconds in a window of 1.15, while the hips swing
            // two and a half torsos across.
            //
            // So the sentence now says what the window is: the angle her
            // arms held whenever she was still, and how wide a stretch that
            // was read across. The stillness is a condition on the
            // measurement, which is true, and not a stretch of time, which
            // was not.
            let held = worst.end - worst.start
            // One moment, one number. The sentence used to quote the average
            // over every still frame of the climb and then name the worst
            // window, so on katie0673 it would have said a hundred and fifty
            // degrees, nearly straight, about a stretch where the arm holding
            // her up was at eighty.
            let local = staticElbowAngle(in: worst, frames: frames)
            let message: String
            if let local {
                // The duration is dropped under four tenths of a second,
                // because a stretch that short is not a stretch and saying
                // "across 0.3 seconds" invites a climber to look for one.
                // The angle is not dropped with it. This used to fall all the
                // way back to the climb-wide average while the finding still
                // pointed at the narrow window, which is the same fault this
                // block was written to fix, kept alive in its own else: on
                // sample0 the sentence said 130 degrees and sent the climber
                // to a stretch where the arms were at 134.
                message = held >= 0.4
                    ? String(format: "At %@ your arms sat at about %d degrees whenever you were still, across %.1f seconds.",
                             timecode(worst.start), Int(local.rounded()), held)
                    : String(format: "At %@ your arms sat at about %d degrees whenever you were still.",
                             timecode(worst.start), Int(local.rounded()))
            } else {
                message = "Your arms sat at about \(Int(m.staticElbowAngle.rounded())) degrees while you were still."
            }
            out.append(Finding(
                kind: .bentArms,
                severity: severity,
                start: worst.start,
                end: worst.end,
                message: message
            ))
        }

        // Weight hanging off the arms during a rest, rather than sitting over
        // the feet. Zero when the climber never rested, which is not the same
        // as a rest taken well.
        //
        // The thresholds are the same physical distances as before, converted
        // from torso lengths to hip widths, which is the unit the measurement
        // now uses: a hip width is about 0.47 of a torso on the real climb.
        if m.comOffsetFromFeet > 0.74 {
            let severity: Severity = m.comOffsetFromFeet > 1.91 ? .dominant
                                   : m.comOffsetFromFeet > 1.49 ? .costly
                                   : m.comOffsetFromFeet > 1.06 ? .moderate : .minor
            let w = worstOffsetWindow(frames: frames) ?? whole
            // In the words a coach uses: which side the hips hung out, and
            // about how far in hip widths, not a percentage of one.
            let amount = m.comOffsetFromFeet > 1.91 ? "almost two hip widths"
                       : m.comOffsetFromFeet > 1.49 ? "about a hip and a half"
                       : m.comOffsetFromFeet > 1.06 ? "about a hip width" : "most of a hip width"
            let side = offsetSide(frames: frames, in: w)
            out.append(Finding(
                kind: .weightOnArms,
                severity: severity,
                start: w.start, end: w.end,
                message: "While you were still, your hips hung \(amount)\(side) of your feet instead of over them."
            ))
        }

        // Dynamic moves caught off the apex.
        //
        // Said as a direction and never as a number. Where a move begins and
        // ends is the least certain thing a single camera gives us, and a
        // frame is thirty three milliseconds at thirty, so "about 180
        // milliseconds off the top of your arc" claims a precision the
        // measurement does not have. Early or late is a thing a climber can
        // act on; a millisecond figure is a thing they can only believe.
        //
        // And it has to be a habit before it is worth saying: one dynamic
        // move is one sample, and a set of errors that do not agree on a
        // direction is noise, whatever their size.
        let offsets = m.deadpointOffsets
        if offsets.count >= minimumDynamicMoves, abs(m.deadpointBias) > consistentBias {
            let late = m.deadpointBias > 0
            let agreeing = offsets.filter { late ? $0 > 0 : $0 < 0 }.count
            // Most of them, not just the mean: one big error in a direction
            // drags a mean and is not a habit either.
            if agreeing * 2 > offsets.count {
                let bias = abs(m.deadpointBias)
                let severity: Severity = bias > 320 ? .costly : bias > 200 ? .moderate : .minor
                let w = worstDeadpointWindow(frames: frames) ?? whole
                let direction = late
                    ? "late, catching on the way back down. Let go a little sooner, so the hand lands as you stop rising."
                    : "early, still driving upward into the hold. Wait for the top of the arc, where you are weightless, and take it there."
                out.append(Finding(
                    kind: .mistimedDynamics,
                    severity: severity,
                    start: w.start, end: w.end,
                    message: "On \(agreeing) of \(offsets.count) dynamic moves your hand arrived \(direction)"
                ))
            }
        }

        // The long way between moves.
        //
        // Against the shortest path from each position to the next, not against
        // a straight line up the wall. A boulder does not offer one of those:
        // the holds are where the setter put them, and a climber who followed a
        // diagonal problem perfectly used to be told they travelled twice as
        // far as they needed to, which was a measurement of the route reported
        // as a fact about the climbing.
        //
        // Nil means there were not enough moves in the clip to read, which is
        // not the same as a climb with no detours in it.
        // Past twenty-eight percent, not eighteen. A volume in the way has
        // to be gone round, and that read as a fifth of the travel wasted
        // on a clean climb over one.
        if let waste = m.moveWaste, waste > wanderingAbove {
            let severity: Severity = waste > 0.50 ? .costly
                                   : waste > 0.38 ? .moderate : .minor
            let share = Int((waste * 100).rounded())
            let w = worstDriftWindow(frames: frames) ?? whole
            out.append(Finding(
                kind: .wandering,
                severity: severity,
                start: w.start, end: w.end,
                // The share is for the whole climb and the window is the
                // worst stretch of it, so the sentence says which is which.
                // Read against a timestamp without that, it claims the
                // climb's figure happened in those two seconds. The bent arms
                // finding already separates the two and this one did not.
                message: "Across the climb, about \(share) percent of the distance your hips covered between moves was sideways or back rather than toward the next hold. The worst of it is here."
            ))
        }

        // Start-stop movement.
        //
        // Judged against this climber's own earlier attempts, never against a
        // number. Log dimensionless jerk is dominated by the pose tracker's noise
        // floor rather than by the climber, so the fixed thresholds this used to
        // carry were calibrated on synthetic fixtures and fired on every real
        // clip. A climber with no history yet gets no finding here, which is the
        // correct answer: you cannot call someone's movement lurchy before you
        // know what their normal looks like.
        // Judged on the per-move number when it is there, because the
        // whole-climb one counts a rest as roughness and this app already has
        // a finding for resting.
        if let value = m.movingJerk, let excess = jerkExcess(value, over: priorJerk) {
            let severity: Severity = excess > 1.5 ? .costly : excess > 0.9 ? .moderate : .minor
            let w = worstJerkWindow(frames: frames) ?? whole
            out.append(Finding(
                kind: .lurchy,
                severity: severity,
                start: w.start, end: w.end,
                message: "This attempt was more start-stop than your usual."
            ))
        }

        // Hesitation.
        if m.pauseTotal > m.duration * 0.35 && m.pauseCount >= 2 {
            let severity: Severity = m.pauseTotal > m.duration * 0.6 ? .costly : .moderate
            let w = longestPauseWindow(frames: frames) ?? whole
            out.append(Finding(
                kind: .hesitation,
                severity: severity,
                start: w.start, end: w.end,
                message: "You spent \(Int(m.pauseTotal.rounded())) of \(Int(m.duration.rounded())) seconds not moving, across \(m.pauseCount) stops."
            ))
        }

        // Hanging outside your contacts.
        //
        // Not a strength problem. When the center of mass is outside the span of
        // your hands and feet, nothing cancels the sideways pull on the outermost
        // one and the body rotates about it. The fix is a second contact on the
        // other side, which is why the drill is about finding the pair rather
        // than about holding on harder.
        if m.swingTotal > 1.0 {
            let severity: Severity = m.swingTotal > 4.0 ? .costly
                                   : m.swingTotal > 2.0 ? .moderate : .minor
            let worst = ForceEngine.swings(frames: frames)
                .max { $0.duration < $1.duration }
            let seconds = Int(m.swingTotal.rounded())
            out.append(Finding(
                kind: .unopposed,
                severity: severity,
                start: worst?.start ?? whole.start, end: worst?.end ?? whole.end,
                message: "For \(seconds) second\(seconds == 1 ? "" : "s") your weight hung outside your hands and feet rather than between them."
            ))
        }

        // Foot precision, per move rather than per climb.
        //
        // The raw count judged a three-move boulder and a thirty-move route by
        // the same number, so a longer climb was faulted for being longer. A
        // climber who resets a foot on nearly every move is imprecise; one who
        // does it eleven times across thirty moves is not, and the old rule
        // called the second worse than the first.
        //
        // The unit is the hand move, because that is what a foot placement
        // serves. When there are too few moves to count, the climb is too short
        // for this finding to mean anything either.
        // Counted against hand moves where they can be counted, and against the
        // clock where they cannot, so the finding is never hostage to another
        // engine declining to read. A move takes about three seconds on real
        // footage, which is what makes the two rates the same rate.
        // Hand landings, not attributable reaches.
        //
        // This used to ask `ReachEngine.read`, which answers a different
        // question: which hand moves are big enough to attribute a
        // body-versus-arm share to, keeping only those past
        // `comparableTravel` and returning nothing at all below
        // `minimumReaches`. On katie0674 that turns four hand landings into
        // no reading, and this finding silently fell back to the clock. A
        // foot placement serves a hand move whatever its size, so the count
        // is of landings.
        //
        // It barely moves these clips, which is the point: climb0514 goes
        // from 8 to 10, realclimb from 6 to 7, katie0674 from nothing to 4,
        // and the other three do not change. It stops the number being the
        // wrong kind of number.
        let landings = [JointID.leftWrist, JointID.rightWrist]
            .map { MetricsEngine.handContacts(frames: frames,
                                              times: frames.map(\.time), joint: $0).count }
            .reduce(0, +)
        let moves: Int? = landings > 0 ? landings : nil
        // Reaches are counted from the wrists and repositionings from the
        // ankles, and those two joints are not seen for the same share of a
        // climb: a hand spends the climb on a hold, small in the frame and
        // behind the body about as often as not, while a foot is out in the
        // open. Dividing one count by the other without allowing for that
        // makes the rate partly a statement about the tracker.
        //
        // Measured: on katie0676 the ankles are visible in 95 percent of the
        // ascent and the wrists in 79, and the uncorrected rate called that
        // climb costly where the corrected one calls it moderate. On the
        // clips where the two joints track equally it changes nothing.
        //
        // Corrected in one direction only. Scaling the denominator up when
        // the hands were seen less often lowers a rate that was inflated by
        // missing reaches; scaling it down when the hands were seen more
        // would invent severity out of a tracking difference, and inventing
        // severity is the failure that matters.
        let ankles = jointSeen(frames, [.leftAnkle, .rightAnkle])
        let wrists = jointSeen(frames, [.leftWrist, .rightWrist])
        let missedReaches = wrists > 0.05 ? max(1, ankles / wrists) : 1
        let units = moves.map { Double($0) * missedReaches }
            ?? (m.duration / Self.secondsPerMove)
        if units >= 1 {
            let perMove = Double(m.footAdjustments) / units
            if perMove >= Self.footResetsPerMove {
                let severity: Severity = perMove >= 1.6 ? .costly
                                       : perMove >= 1.0 ? .moderate : .minor
                let w = busiestFootWindow(frames: frames) ?? whole
                // Said against the clock, not against the move count.
                //
                // The rate below still divides by moves, because its bars
                // were set against that same count and changing one without
                // the other would simply silence the finding. But the
                // sentence is read by a climber, and the move count is one
                // we have measured to be wrong: counted by eye off
                // katie0676, she makes about six hand moves in the 6.8
                // seconds from 3.1s, roughly one every 1.1 seconds, where
                // the detector finds four in the whole 13.4 second ascent
                // and `secondsPerMove` assumes one every three. So the
                // sentence gives the duration, which is measured, instead of
                // a count of moves that is about a third of the moves made.
                let over = String(format: "in %.0f seconds", m.duration)
                out.append(Finding(
                    kind: .impreciseFeet,
                    severity: severity,
                    start: w.start, end: w.end,
                    message: "You repositioned a foot after placing it \(m.footAdjustments) times \(over)."
                ))
            }
        }

        out += techniqueFindings(frames: frames)
        return out.sorted { $0.severity > $1.severity }
    }

    /// The share of frames in which at least one of these joints was found.
    static func jointSeen(_ frames: [PoseFrame], _ ids: [JointID]) -> Double {
        guard !frames.isEmpty else { return 0 }
        let n = frames.filter { f in ids.contains { f.pt($0) != nil } }.count
        return Double(n) / Double(frames.count)
    }

    // MARK: - The coaches' list
    //
    // Five faults named in the technique sources under docs/technique-sources
    // that a pose can see and nothing above measured. Each needs a pattern, not
    // one event: a single high step is a rock-over and a single held lock-off
    // is a roof lip.

    /// Share of upward reaches made with the feet still before it is a finding.
    static let overReachingShare = 0.5
    static let squareHipsShare = 0.4
    static let highStepShare = 0.3
    static let hipsBehindShare = 0.5
    static let flaredSeconds = 1.5

    static func techniqueFindings(frames: [PoseFrame]) -> [Finding] {
        let t = TechniqueEngine.read(frames: frames)
        var out: [Finding] = []

        if let share = t.feetStayedShare, share >= overReachingShare,
           t.feetStayed.count >= 2, let first = t.feetStayed.first {
            let severity: Severity = share >= 0.8 ? .costly : share >= 0.65 ? .moderate : .minor
            out.append(Finding(
                kind: .overReaching, severity: severity,
                start: max(0, first.start - 0.6), end: first.end,
                message: "On \(t.feetStayed.count) of \(t.upwardReaches.count) upward reaches your feet stayed where they were and the arm did the work."
            ))
        }

        if let share = t.squareShare, share >= squareHipsShare,
           t.squareAndBent.count >= 2, let first = t.squareAndBent.first {
            let severity: Severity = share >= 0.75 ? .costly : share >= 0.55 ? .moderate : .minor
            out.append(Finding(
                kind: .squareHips, severity: severity,
                start: max(0, first.start - 0.4), end: first.end,
                message: "On \(t.squareAndBent.count) of \(t.hipJudged) reaches your hips were square to the wall and the arm caught bent."
            ))
        }

        if let held = t.longestLockOff {
            // What is measured is the hand, not the climber: the hand stays
            // still on its hold and the arm stays bent. The climber is free
            // to be moving, and on both clips this fires on they were, by
            // well over a torso, so a sentence that says they held
            // themselves still is describing something that did not happen.
            // Locking off in order to walk the feet up is the normal use of
            // the position, and the cost being named is the arm being bent
            // that whole time, which is true either way.
            let s = held.duration
            let severity: Severity = s >= 5 ? .costly : s >= 3.5 ? .moderate : .minor
            out.append(Finding(
                kind: .lockOffHeld, severity: severity,
                start: held.start, end: held.end,
                message: String(format: "Your arm stayed bent with the hand still on its hold for %.1f seconds.", s)
            ))
        }

        let stretches = t.flareStretches
        if t.flaredSeconds >= flaredSeconds, let worst = t.longestFlare {
            let severity: Severity = t.flaredSeconds >= 5 ? .costly
                                   : t.flaredSeconds >= 3 ? .moderate : .minor
            out.append(Finding(
                kind: .elbowsFlared, severity: severity,
                start: worst.start, end: worst.end,
                // What the detector measures, which stopped being "above its
                // shoulder with the hand below it" when that condition was
                // replaced: it asked for a forearm folded sharply down from a
                // raised elbow and was true in one arm frame out of three
                // thousand. The sentence was left behind and would have told
                // a climber about a pose nobody climbs in.
                //
                // The seconds are the whole climb's worth, and the window is
                // only the longest stretch of it. Said as one duration, that
                // is a stretch the climber can look for and will not find, so
                // a climb with more than one stretch says so and says which
                // one it is sending them to.
                message: stretches.count > 1
                    ? String(format: "An elbow stayed out above the line from your shoulder to your hand, instead of dropping under it, over %d stretches of this climb, %.1f seconds in all. The longest of them is here.", stretches.count, t.flaredSeconds)
                    : String(format: "For %.1f seconds an elbow stayed out above the line from your shoulder to your hand, instead of dropping under it.", t.flaredSeconds)
            ))
        }

        if let share = t.hipsBehindShare, share >= hipsBehindShare,
           t.hipsBehind.count >= 2, let first = t.hipsBehind.first {
            let severity: Severity = share >= 0.8 ? .costly : share >= 0.65 ? .moderate : .minor
            out.append(Finding(
                kind: .hipsBehind, severity: severity,
                start: max(0, first.start - 0.6), end: first.end,
                message: "On \(t.hipsBehind.count) of \(t.hipsJudgedForLead) reaches across, your hips stayed on the far side of your other hand while the arm went: the reach was longer than it needed to be."
            ))
        }

        if let share = t.highStepShare, share >= highStepShare,
           t.highSteps.count >= 2, let first = t.highSteps.first {
            let severity: Severity = share >= 0.6 ? .costly : share >= 0.45 ? .moderate : .minor
            out.append(Finding(
                kind: .highStep, severity: severity,
                start: max(0, first.time - 0.6), end: first.time + 0.6,
                message: "\(t.highSteps.count) of \(t.steps.count) foot moves landed near hip height."
            ))
        }
        return out
    }

    // MARK: - Pointing at a moment
    //
    // Every finding names a window. Most of them are found the same way: score
    // each frame, then take the best run of frames a second or so long. One
    // helper does that, and each finding supplies its own score.

    typealias Window = (start: Double, end: Double)

    /// How long a window is, in seconds. Long enough to watch, short enough to
    /// be about one thing.
    private static let windowSeconds = 1.2

    /// The run of frames with the highest total score. `score` returns nil for a
    /// frame that cannot be judged, and those frames never anchor a window.
    private static func bestWindow(frames: [PoseFrame],
                                   score: (PoseFrame) -> Double?) -> Window? {
        let scored: [(t: Double, v: Double)] = frames.compactMap {
            guard let v = score($0) else { return nil }
            return (t: $0.time, v: v)
        }
        guard scored.count >= 3 else { return nil }

        var best: (start: Double, end: Double, total: Double)?
        var j = 0, running = 0.0
        for i in 0..<scored.count {
            running += scored[i].v
            while scored[i].t - scored[j].t > Self.windowSeconds {
                running -= scored[j].v
                j += 1
            }
            if best == nil || running > best!.total {
                best = (scored[j].t, scored[i].t, running)
            }
        }
        guard let best, best.end > best.start else { return nil }
        return (best.start, best.end)
    }

    /// The stretch where the arms were most bent while the climber was barely
    /// moving. Scored per frame rather than per pause, because a climb with no
    /// pause in it still has a worst moment, and the old version returned
    /// nothing at all for one: which is how every finding ended up at 0:00.
    static func worstStaticElbowWindow(frames: [PoseFrame]) -> Window? {
        // Over the frames that have a centre of mass. Built over all of
        // them, the speed series came up short whenever one frame lacked
        // a body, and the window was given up on: the real clip's bent
        // arms were then pinned to the whole climb from 0:00.
        let usable = frames.filter { $0.com != nil }
        let times = usable.map { $0.time }
        let speeds = MetricsEngine.speedSeries(path: usable.compactMap { $0.com }, times: times)
        guard speeds.count == usable.count else { return nil }
        var speedAt: [Double: Double] = [:]
        for (i, f) in usable.enumerated() { speedAt[f.time] = speeds[i] }

        // The same quantity the metric reports, against the same stillness,
        // so the stretch the climber is sent to look at is the worst stretch
        // of the thing the sentence is about. It used to be the mean of both
        // arms with nothing filtered, measured against a hardcoded speed, and
        // the two disagreed by as much as seventy degrees.
        let lengths = MetricsEngine.limbLengths(usable)
        let still = MetricsEngine.stillSpeed(of: usable)
        return bestWindow(frames: usable) { f in
            guard let speed = speedAt[f.time], speed < still,
                  let holding = MetricsEngine.holdingElbow(f, lengths: lengths) else { return nil }
            // A bent arm should score high, so the angle is inverted.
            return 180 - holding
        }
    }

    /// The angle in the window being pointed at, which is what the sentence
    /// quotes. Quoting the whole-climb average instead was telling a climber
    /// a number about one part of their climb and a timecode about another.
    static func staticElbowAngle(in window: Window, frames: [PoseFrame]) -> Double? {
        // Over the still frames only, because the sentence says "while you
        // were still" and a number that included the moving ones would not be
        // the number it claims to be.
        let usable = frames.filter { $0.com != nil }
        let speeds = MetricsEngine.speedSeries(path: usable.compactMap { $0.com },
                                               times: usable.map(\.time))
        guard speeds.count == usable.count else { return nil }
        let still = MetricsEngine.stillSpeed(of: usable)
        let lengths = MetricsEngine.limbLengths(usable)
        var angles: [Double] = []
        for (i, f) in usable.enumerated() where f.time >= window.start && f.time <= window.end {
            guard speeds[i] < still, let holding = MetricsEngine.holdingElbow(f, lengths: lengths)
            else { continue }
            angles.append(holding)
        }
        guard !angles.isEmpty else { return nil }
        return angles.reduce(0, +) / Double(angles.count)
    }

    /// A clip time as the scrubber shows it.
    static func timecode(_ t: Double) -> String {
        let m = Int(t) / 60, s = Int(t) % 60
        return String(format: "%d:%02d", m, s)
    }

    /// Which side of the feet the centre of mass sat in a window, as seen
    /// in the clip: " to the left" or " to the right", or nothing when it
    /// was not clearly one side.
    static func offsetSide(frames: [PoseFrame], in w: Window) -> String {
        var sum = 0.0, n = 0.0
        for f in frames where f.time >= w.start && f.time <= w.end {
            guard let com = f.com, let base = MetricsEngine.baseOfSupport(f) else { continue }
            sum += Double(com.x) - base; n += 1
        }
        guard n > 0 else { return "" }
        let mean = sum / n
        if abs(mean) < 0.005 { return "" }
        return mean < 0 ? " to the left" : " to the right"
    }

    /// Where the center of mass hung furthest out from over the feet.
    static func worstOffsetWindow(frames: [PoseFrame]) -> Window? {
        bestWindow(frames: frames) { f in
            guard let com = f.com,
                  let base = MetricsEngine.baseOfSupport(f),
                  let torso = MetricsEngine.torsoLength(f), torso > 0.02 else { return nil }
            return abs(Double(com.x) - base) / torso
        }
    }

    /// Where the movement was roughest, measured the same way the metric is:
    /// the magnitude of the third derivative of the center-of-mass path.
    static func worstJerkWindow(frames: [PoseFrame]) -> Window? {
        let usable = frames.filter { $0.com != nil }
        guard usable.count > 8 else { return nil }
        let path = usable.compactMap { $0.com }
        let times = usable.map { $0.time }

        var magnitude = [Double](repeating: 0, count: usable.count)
        for i in 3..<usable.count {
            let dt = max((times[i] - times[i - 3]) / 3, 0.0005)
            // Third difference, which is jerk up to a constant factor.
            let x = Double(path[i].x - 3 * path[i - 1].x + 3 * path[i - 2].x - path[i - 3].x)
            let y = Double(path[i].y - 3 * path[i - 1].y + 3 * path[i - 2].y - path[i - 3].y)
            magnitude[i] = (x * x + y * y).squareRoot() / (dt * dt * dt)
        }

        var byTime: [Double: Double] = [:]
        for (i, f) in usable.enumerated() { byTime[f.time] = magnitude[i] }
        return bestWindow(frames: usable) { byTime[$0.time] }
    }

    /// Where the climber drifted furthest sideways of their own average line.
    static func worstDriftWindow(frames: [PoseFrame]) -> Window? {
        let xs = frames.compactMap { $0.com?.x }.map(Double.init)
        guard !xs.isEmpty else { return nil }
        let mean = xs.reduce(0, +) / Double(xs.count)
        return bestWindow(frames: frames) { f in
            guard let com = f.com else { return nil }
            return abs(Double(com.x) - mean)
        }
    }

    /// The dynamic move caught furthest from the top of its arc.
    static func worstDeadpointWindow(frames: [PoseFrame]) -> Window? {
        let usable = frames.filter { $0.com != nil }
        guard usable.count > 2 else { return nil }
        let apexes = MetricsEngine.verticalApexes(path: usable.compactMap { $0.com },
                                                  times: usable.map { $0.time })
        guard let last = frames.last?.time else { return nil }
        // The apexes are the moments worth watching. The last one is as good a
        // pick as any without re-deriving which hand arrived when, and it is the
        // one still fresh in the climber's memory.
        guard let apex = apexes.last else { return nil }
        return (max(0, apex - 0.6), min(last, apex + 0.6))
    }

    /// The longest stretch of not moving.
    static func longestPauseWindow(frames: [PoseFrame]) -> Window? {
        let times = frames.map { $0.time }
        let path = frames.compactMap { $0.com }
        guard path.count == times.count else { return nil }
        let stops = MetricsEngine.pauses(path: path, times: times,
                                         torso: MetricsEngine.medianTorso(frames) ?? 0.2)
        guard let longest = stops.max(by: { ($0.end - $0.start) < ($1.end - $1.start) })
        else { return nil }
        return (longest.start, longest.end)
    }

    /// The second and a bit containing the most foot repositions.
    static func busiestFootWindow(frames: [PoseFrame]) -> Window? {
        let moments = MetricsEngine.footAdjustmentTimes(frames: frames)
        guard let first = moments.first else { return nil }
        guard moments.count > 1 else { return (max(0, first - 0.6), first + 0.6) }

        var best = (start: first, count: 0)
        for anchor in moments {
            let n = moments.filter { $0 >= anchor && $0 <= anchor + Self.windowSeconds }.count
            if n > best.count { best = (anchor, n) }
        }
        return (max(0, best.start - 0.3), best.start + Self.windowSeconds)
    }

    // MARK: - Smoothness, relative to yourself

    /// How much rougher this attempt was than this climber's own usual, in
    /// natural-log units, or nil when there is no usual yet or it was not worse.
    ///
    /// Three prior attempts is the minimum. Two give a median that is really
    /// just one of them, and a threshold set by a single earlier climb would be
    /// as arbitrary as the fixed one this replaced.
    static let minimumHistory = 3
    /// How far above the median counts as a real difference rather than spread.
    static let jerkMargin = 0.45

    static func jerkExcess(_ value: Double, over history: [Double]) -> Double? {
        let usable = history.filter { $0 != 0 }
        guard usable.count >= Self.minimumHistory else { return nil }
        let sorted = usable.sorted()
        let median = sorted.count % 2 == 1
            ? sorted[sorted.count / 2]
            : (sorted[sorted.count / 2 - 1] + sorted[sorted.count / 2]) / 2
        let excess = value - median
        return excess > Self.jerkMargin ? excess : nil
    }
}
