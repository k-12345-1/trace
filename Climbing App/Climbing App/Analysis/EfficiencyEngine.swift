import Foundation
import CoreGraphics

/// How much of the effort went into getting up the route.
///
/// ## What this is
///
/// Five steps, worst to best. It is a **composite of things Trace measures**,
/// weighted here, and not a measurement of its own: nobody is reading joules
/// off a climber. Every part of it is a number already on the climb, every
/// weight is written down below, and the grade always names the thing that cost
/// the most, so it can be argued with rather than just believed.
///
/// ## Why these five
///
/// Each one is energy spent that did not raise you up the wall, and each is
/// scale-free so it does not depend on how far away the phone was.
///
/// - **Round trips** are movement that ended where it began. The most direct
///   waste there is, so it carries the most weight.
/// - **Re-lifting** is height gained, lost and gained again. Lifting your own
///   mass is the one cost on a climb you cannot avoid, and paying it twice is
///   the one you can.
/// - **Between moves** is travel beyond the shortest path from each position to
///   the next one. Not beyond a straight line up the wall: a boulder does not
///   offer one, and a climber who followed a diagonal problem perfectly would
///   score badly against a vertical. Both ends of each of these lines are
///   places the climber actually was, so going further than one of them is a
///   detour they took rather than a shape the route forced on them.
/// - **Bent arms** while still is load held by muscle that a straight arm hands
///   to bone. It is not distance, it is the rate you burn while not moving.
/// - **Hanging about** is time under tension with nothing to show for it.
///
/// A component that cannot be read on this climb is dropped and the rest are
/// reweighted. A climb too short to have moves in it has nothing to say about
/// the travel between them, one with no still moments has no elbow angle worth
/// quoting, and averaging a zero in for either would read as a climber doing
/// well at something they never did.
enum EfficiencyEngine {

    enum Grade: Int, Comparable, CaseIterable {
        case veryInefficient = 1, inefficient, mixed, efficient, veryEfficient
        static func < (l: Grade, r: Grade) -> Bool { l.rawValue < r.rawValue }

        var label: String {
            switch self {
            case .veryEfficient:   return "Very efficient"
            case .efficient:       return "Efficient"
            case .mixed:           return "Mixed"
            case .inefficient:     return "Inefficient"
            case .veryInefficient: return "Very inefficient"
            }
        }
    }

    /// What a component is a reading of.
    ///
    /// Two components can be two readings of one thing, and then they are
    /// charged once rather than twice. Round trips and re-lifting are both
    /// movement that ended where it began: re-lifting is the vertical special
    /// case of a round trip. Charging both made a drop and re-climb cost about
    /// twice what the identical wasted movement cost sideways, which is a
    /// statement about the camera's axes rather than about the climbing.
    ///
    /// Measured rather than argued. The same excursion, same length and same
    /// duration, run up and down and then out and back, came out two grades
    /// apart: inefficient against mixed.
    enum Family {
        case waste, wander, elbow, pause
    }

    /// One thing that cost energy, and how much of the total it was.
    struct Component: Identifiable {
        let name: String
        /// 0 is free, 1 is as bad as this measure gets.
        let cost: Double
        let weight: Double
        /// What the number actually was, for showing.
        let detail: String
        /// Which reading this is one of. Components sharing a family are
        /// charged once, at the worst of them.
        let family: Family

        var id: String { name }
        var contribution: Double { cost * weight }
    }

    struct Reading {
        let grade: Grade
        /// 0 is nothing wasted, 1 is everything.
        let cost: Double
        let components: [Component]

        /// The one that cost the most, which is what the grade is mostly about.
        /// The part the card names in "Most of it was X".
        ///
        /// By contribution, so the weights decide it, and on two of the six
        /// clips they decide it against what every other weighting would say.
        /// katie0672 is the clean case: between moves and hanging about both
        /// read a cost of 0.20, equally bad by their own measures, and the
        /// sentence names between moves purely because its weight is 0.18
        /// against 0.12. Under equal weights, and under four of the five
        /// single-weight variations, the climber would be told hanging about
        /// instead. katie0676 moves the same way.
        ///
        /// katie0673 and katie0674 name the same part under every weighting,
        /// and climb0514 and realclimb under six of seven.
        ///
        /// Nothing here is false: it is the largest part of the cost, by the
        /// definition of cost the page is explaining. But on a near tie the
        /// sentence is decided by a number nobody has justified, and whoever
        /// owns this screen should know that before trusting it. `WEIGHTS=1
        /// ./judge` prints which clips move.
        var worst: Component? {
            components.max { $0.contribution < $1.contribution }
        }
    }

    // MARK: The rubric
    //
    // Each `ceiling` is the value at which that measure is counted as as bad as
    // it gets. They are judgements, set where a climber would call the thing
    // plainly bad, and they are here rather than buried so they can be moved.

    static let wasteCeiling   = 0.35     // share of travel that was a round trip
    static let liftCeiling    = 0.60     // extra height re-lifted, as a fraction
    static let wanderCeiling  = 0.45     // share of travel that was not toward the next position
    /// Degrees; at or above this an arm costs nothing.
    ///
    /// A hundred and fifty, not a hundred and seventy. An arm reaching
    /// forward to the wall is foreshortened seen from the floor, so a
    /// genuinely straight resting arm reads about a hundred and fifty in the
    /// picture: that is the measurement `FindingEngine.bentArmsBelow` was
    /// calibrated against, and it is why the findings say nothing about an
    /// arm at that angle. This said otherwise. On five real clips it charged
    /// a third of the full bent-arm penalty for arms the findings had already
    /// judged fine, and on one of them that was the largest single part of
    /// the cost. Two engines reading the same arm have to mean the same thing
    /// by straight.
    static let elbowFloor     = 150.0
    /// And at or below this it costs everything. A right angle is hanging off
    /// the muscle rather than the bone, which is the whole of what the
    /// measure is about.
    static let elbowCeiling   = 95.0
    static let pauseCeiling   = 0.50     // share of the climb spent not moving

    /// Five more inherited numbers, and unlike the cut points these had never
    /// been looked at at all. They decide the cost before it reaches a cut, so
    /// the ordering check the footage did support is only worth something if
    /// the ordering survives them.
    ///
    /// Re-ranking the six clips with the weights replaced:
    ///
    ///   as they are         0673 0672 0676 0514 0674 realclimb
    ///   all five equal      0673 0672 0676 0514 0674 realclimb
    ///   round trips heavy   0673 0672 0676 0674 0514 realclimb
    ///   between moves heavy 0673 0672 0514 0676 0674 realclimb
    ///   bent arms heavy     0673 0672 0676 0514 realclimb 0674
    ///   re-lifting heavy    0673 0672 0514 0676 0674 realclimb
    ///   hanging about heavy 0673 0672 0676 0514 0674 realclimb
    ///
    /// Two things fall out. The ends are solid: katie0673 and katie0672 are
    /// the two cleanest climbs under every weighting, in that order, and
    /// realclimb is the worst under all but one. And the weights do no
    /// ordering work that equal weights would not do, since the neutral
    /// ranking is identical to the current one.
    ///
    /// The middle three are not solid. katie0676, climb0514 and katie0674 sit
    /// within 0.08 of each other and adjacent pairs swap under single weight
    /// changes. climb0514 and katie0674 straddle the 0.30 cut, so the
    /// difference between efficient and mixed on those two clips depends on
    /// weights nobody has justified. That is a sharper statement of the gap
    /// than the cut points alone: it is not only where the lines are, it is
    /// what order the climbs arrive in before the lines are applied.
    ///
    /// The ordering check against footage therefore supports the ends of the
    /// scale and not the middle of it.
    ///
    /// One way out of needing graded climbs was looked for and does not
    /// exist, which is worth saying so nobody spends a day on it. Trace does
    /// measure energy: `BodyScale.work` gives the joules lifted, gross and
    /// net, and the difference is work that raised nobody. If the five
    /// components could be expressed in joules the weights would follow from
    /// physics instead of from taste.
    ///
    /// They cannot. That difference is gravitational and vertical, so it is
    /// exactly the re-lifting component and nothing else. Round trips that
    /// run sideways cost real energy and register nothing: climb0514 has a
    /// verified round trip at 17.6-21.3s, 2.15 torsos travelled for nothing,
    /// and its re-lifting reads zero because the excursion is mostly
    /// horizontal. Between moves, bent arms and hanging about are not
    /// gravitational work at all.
    ///
    /// So the one objective quantity available speaks to one of the five
    /// weights and is silent on the other four, which is the same reason the
    /// caveat says this is not a measurement of energy. The weights need
    /// graded climbs; there is no shortcut hiding in the physics.
    ///
    /// Then the question a climber is actually affected by, which is not the
    /// ranking but the word on their screen. The grade each clip gets under
    /// those same weightings:
    ///
    ///   climb0514  Efficient       under every one
    ///   katie0672  Very efficient  under every one
    ///   katie0673  Very efficient  under every one
    ///   katie0676  Efficient       or very efficient
    ///   realclimb  Inefficient     or mixed
    ///   katie0674  Mixed           or efficient, or inefficient
    ///
    /// Half the set is robust and half is not, and katie0674 spans three
    /// bands. The reason is worth keeping, because it generalises: her cost
    /// is almost entirely one component, bent arms, sitting at its ceiling of
    /// 1.00. A climb whose cost is concentrated in one measure is maximally
    /// sensitive to that measure's weight, and a climb with its cost spread
    /// across several is not. So the climbers most likely to be told
    /// something unstable are the ones with a single dominant fault, which is
    /// also the group the coaching is most confident about.
    ///
    /// `WEIGHTS=1 ./judge` reproduces this.
    ///
    /// How far that reaches was then traced, because an unstable number that
    /// drives advice is a different thing from an unstable number that is
    /// only displayed. This grade is only displayed. Every reference to it
    /// outside this file is in EfficiencyBadge: the word, the tint, the dots
    /// and the accessibility label. Nothing else reads it.
    ///
    /// What a climber is told to do comes from elsewhere. FocusEngine picks a
    /// focus from `climb.findings.first`, the drills hang off `finding.kind`,
    /// StrengthEngine reads the metrics, PatternEngine reads the metrics, and
    /// RouteRecommender uses route grades rather than this one. All of those
    /// rest on findings and measurements that have been checked against the
    /// footage.
    ///
    /// So the weights and the cut points decide a summary word and the
    /// coloured dots beside it. They do not decide which fault a climber is
    /// shown, which moment they are sent to watch, or which drill they are
    /// given. That does not make an unstable word harmless, since they read
    /// it, but it bounds what is at risk and it is worth knowing before
    /// anybody treats this as the most urgent thing in the grading.
    /// One thing the families do not cover, measured rather than assumed.
    ///
    /// The caveat names round trips and re-lifting as two readings of one
    /// movement, and the family mechanism charges only the worse of them.
    /// Round trips and between moves are in different families and both are
    /// charged, and they also share travel: weighting each counted move's
    /// detour by how much of it falls inside a reported excursion, 35 percent
    /// of climb0514's whole between-moves detour lies inside its round trip,
    /// 21 percent of realclimb's inside one of its three, and 7 percent of
    /// katie0676's.
    ///
    /// That was a time overlap, and quoting it as a percentage of the
    /// between-moves detour made it sound larger than it is. The travel
    /// itself was then measured: the steps that lie inside an excursion and
    /// also carry part of a move's detour, the detour attributed across a
    /// move's steps by length.
    ///
    ///   climb0514  round trips charge 2.15 torsos, between moves 0.12,
    ///              both charge 0.04
    ///   realclimb  5.41, 0.25, both 0.06
    ///   katie0676  1.29, 0.06, both 0.00
    ///
    /// So the double charge is real and negligible: four hundredths of a
    /// torso on climb0514, which is 30 percent of the small number and 2
    /// percent of the large one. Quoting the first of those was the
    /// misleading way to say it.
    ///
    /// That settles the question rather than leaving it open. Merging
    /// `.waste` and `.wander` into one family would discard a mostly
    /// independent measure to avoid a two percent overlap, and on katie0676
    /// the overlap is nothing at all. They stay separate.
    ///
    /// What the overlap does still settle is that the two percentages on the
    /// card are not disjoint shares of travel, so they cannot be added and
    /// are not a ranked series. The bar lengths need not follow them; they
    /// follow the contribution, which is what the rows are ordered by and
    /// what the sentence names.
    static let wasteWeight  = 0.28
    static let liftWeight   = 0.24
    static let wanderWeight = 0.18
    static let elbowWeight  = 0.18
    static let pauseWeight  = 0.12

    /// Cut points on the weighted cost. Below the first is the best grade.
    ///
    /// Inherited numbers. Where they belong cannot be settled without a spread
    /// of real climbs graded by somebody who watched them, and six clips are
    /// not a spread. What has been settled, in GradeLadderTests, is the part
    /// that does not need one.
    ///
    /// Taking a real climb and adding one fault on a dial, the cost goes
    /// 0.024, 0.114, 0.189, 0.367, 0.461, 0.540, and the grades come in order
    /// with no band skipped: very efficient, efficient, mixed, inefficient.
    /// One fault at full tilt tops out around 0.62, so the worst band asks for
    /// more than one thing done badly; a climb with wandering, round trips and
    /// folded arms together reaches 0.849.
    ///
    /// So the bands are ordered, each is reachable, a climb getting worse
    /// passes through them rather than jumping, and the top of the scale is
    /// not a dead zone. None of that says the cuts are in the right places.
    /// It says they are not in absurd ones.
    ///
    /// How much that matters was then measured, and it matters more than it
    /// looked. The grade a climber sees is this, capped by the findings, so
    /// the hope was that the cap carries the weight and these numbers decide
    /// less than they appear to. It does not. On all six clips the grade shown
    /// is the grade these cuts give, and the cap never lowers one: the only
    /// clip where it binds is katie0674, where it says mixed and the cuts
    /// already said mixed.
    ///
    /// The costs also sit close to the lines. climb0514 at 0.276 is 0.024
    /// under the 0.30 cut, katie0674 at 0.319 is 0.019 over it, and realclimb
    /// at 0.494 is 0.014 over the 0.48.
    ///
    /// That was first written up as these numbers deciding labels by a hair,
    /// which overstated it, so the fragility was measured instead of
    /// described. Moving every cut together: at plus or minus 0.01 no label
    /// on any clip changes; at plus 0.02 two of six change, katie0674 to
    /// efficient and realclimb to mixed; at minus 0.04 one changes, climb0514
    /// to mixed; and out to plus or minus 0.06 it is still those same one or
    /// two. The labels are not balanced on a knife edge. The cuts would have
    /// to be wrong by more than about 0.02 before any climber saw a different
    /// word.
    ///
    /// Nor is the clustering near boundaries a symptom. The bands are 0.15
    /// wide, so a cost falling anywhere in one lands within 0.025 of a cut
    /// about a third of the time by arithmetic alone. Three of six is a half,
    /// which with six clips is what chance looks like. It is what banding
    /// does, not evidence the cuts are in the wrong place.
    ///
    /// So the honest size of this: the cut points decide every label on this
    /// footage, the cap never overrides them, and they are inherited and
    /// unjustified, but they are robust to the scale of error anyone would
    /// plausibly be arguing about. It is still the largest open thing in the
    /// grading and only a spread of climbs graded by somebody who watched
    /// them closes it. It is not an emergency.
    ///
    /// GradeAgreesTests.theCapIsNotCurrentlyDeciding pins the first half, so
    /// if the cap ever does start changing a grade, that is a change somebody
    /// hears about.
    static let cuts: [Double] = [0.15, 0.30, 0.48, 0.68]

    // MARK: Reading one climb

    static func read(_ climb: Climb) -> Reading? {
        guard climb.metrics.isTrustworthy else { return nil }
        let m = climb.metrics
        let climbing = MetricsEngine.ascent(climb.frames)

        var parts: [Component] = []

        if let waste = WasteEngine.read(frames: climbing), waste.total > 0 {
            parts.append(Component(
                name: "Round trips",
                cost: clamp(waste.share / wasteCeiling),
                weight: wasteWeight,
                detail: "\(Int((waste.share * 100).rounded()))% of your travel ended where it began",
                family: .waste))
        }

        // The torso comes from the frames rather than the path, because the
        // path is a line of points and a line has no scale on it.
        if let torso = MetricsEngine.medianTorso(climb.frames),
           let lift = BodyScale.lift(path: m.comPath, torso: torso),
           lift.net > 0.0001 {
            parts.append(Component(
                name: "Re-lifting",
                cost: clamp((lift.ratio - 1) / liftCeiling),
                weight: liftWeight,
                // A climb with no drop in it can come out a hair under 1.0,
                // because the net rise is measured between the lowest and
                // highest points of the path and the gross between the turns.
                // "-2% of your height was gained twice" is not a sentence.
                detail: lift.ratio <= 1.005
                    ? "none of your height was gained twice"
                    : "\(Int(((lift.ratio - 1) * 100).rounded()))% of your height was gained twice",
                family: .waste))
        }

        // Nil means there were not enough moves to read, not a perfect line.
        if let waste = m.moveWaste {
            parts.append(Component(
                name: "Between moves",
                cost: clamp(waste / wanderCeiling),
                weight: wanderWeight,
                detail: "\(Int((waste * 100).rounded()))% of your travel was not toward the next hold",
                family: .wander))
        }

        if m.staticElbowAngle > 0 {
            parts.append(Component(
                name: "Bent arms",
                cost: clamp((elbowFloor - m.staticElbowAngle) / (elbowFloor - elbowCeiling)),
                weight: elbowWeight,
                // With the seconds, because without them this row is the only
                // one of the five that is a rate rather than a share of the
                // climb, and on katie0674 it is the largest part of the grade
                // while resting on about a tenth of the climb. Multiplying it
                // by that share was measured and rejected: across the six
                // clips the still share runs 11 to 17 percent, so the product
                // divides the whole component by about four and moves two
                // climbers a grade without separating a briefly bent climber
                // from a long bent one. That is a change to the weight
                // wearing a measurement's clothes, and the weights are what
                // need graded climbs. Saying the duration costs nothing and
                // stops the number implying a whole climb.
                detail: m.staticElbowSeconds > 0
                    ? String(format: "%d° across the %.1fs you were still",
                             Int(m.staticElbowAngle.rounded()), m.staticElbowSeconds)
                    : "\(Int(m.staticElbowAngle.rounded()))° while still",
                family: .elbow))
        }

        if m.duration > 0 {
            // Of the climb that was actually seen, not of the whole clip.
            //
            // A pause can only be found in frames that tracked, so dividing by
            // the full duration charges the untracked part of a climb as
            // movement. It is not a rounding error: katie0674 tracks 62% of
            // its frames, and the stretch where she hangs still from six to
            // seven seconds falls in a hole where Vision had fewer than six
            // joints it trusted. Trace cannot say she was still there, but it
            // should not count that second as time she spent moving either.
            let seen = m.duration * max(m.trackingConfidence, 0.01)
            let share = min(1, m.pauseTotal / seen)
            parts.append(Component(
                name: "Hanging about",
                cost: clamp(share / pauseCeiling),
                weight: pauseWeight,
                detail: "\(Int((share * 100).rounded()))% of the climb not moving",
                family: .pause))
        }

        guard !parts.isEmpty else { return nil }

        // Reweight over what could actually be read.
        //
        // Charged by family, at the worst reading in each, so two readings of
        // one thing cost what one of them costs. The weights stay in the
        // denominator either way: a component that was read and came to
        // nothing is evidence that nothing was wasted there, and dropping it
        // out of the divisor would turn that into a higher cost.
        // The denominator is what the numerator could actually have reached.
        // A family contributes its largest weight and no more, because only
        // its worst reading is ever charged. Summing every weight instead left
        // the cost unable to pass 0.76 however badly somebody climbed, which
        // put the worst grade in the last eighth of a scale meant to give it
        // a third.
        let byFamily = Dictionary(grouping: parts, by: \.family).values
        let total = byFamily.reduce(0.0) { $0 + ($1.map(\.weight).max() ?? 0) }
        let charged = byFamily.reduce(0.0) { $0 + ($1.map(\.contribution).max() ?? 0) }
        let cost = total > 0 ? charged / total : 0

        return Reading(grade: capped(grade(for: cost), by: climb.findings), cost: cost,
                       components: parts.sorted { $0.contribution > $1.contribution })
    }

    /// The grade cannot sit above what the page under it says.
    ///
    /// The cost is built from five components and the findings are fourteen
    /// kinds, so a fault with no component behind it moved the words on the
    /// page and left the grade alone. With six clips that shows up directly:
    /// katie0514 came out very efficient under two moderate findings while
    /// katie0676 came out mixed under a moderate and a minor. The same
    /// severity has to mean the same thing on the same screen, and a reader
    /// is entitled to assume the headline agrees with the list beneath it.
    ///
    /// Only ever downward. The findings can take a grade away and never give
    /// one, because a climb nothing was found wrong with may still have been
    /// wasteful in ways the findings do not name.
    ///
    /// And only the findings that are readings of something this cost
    /// charges. The grade is about where the effort went, not about
    /// technique in general: a high step or a late catch is worth telling a
    /// climber about and is not a statement that the climb was wasteful.
    ///
    /// That distinction came from the footage. climb0514 is six frames of
    /// steady, controlled upward movement, costs 0.128, and was being called
    /// Mixed because it steps too high: a climb in the top band by every
    /// measure the grade is made of, dropped two bands by a fault the grade
    /// does not measure. Worse, it then graded below katie0676, which costs
    /// twice as much.
    static let gradedKinds: Set<LeakKind> = [.bentArms, .wandering, .hesitation]

    static func capped(_ grade: Grade, by findings: [Finding]) -> Grade {
        let relevant = findings.filter { gradedKinds.contains($0.kind) }
        switch relevant.map(\.severity).max() ?? .negligible {
        case .dominant, .costly: return min(grade, .mixed)
        case .moderate:          return min(grade, .efficient)
        default:                 return grade
        }
    }

    static func grade(for cost: Double) -> Grade {
        for (i, cut) in cuts.enumerated() where cost < cut {
            return Grade(rawValue: 5 - i) ?? .mixed
        }
        return .veryInefficient
    }

    static func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }

    /// Said wherever the grade is, because a single letter grade invites more
    /// trust than a weighted average of five proxies has earned.
    ///
    /// It used to stop at "a weighted summary of five things", and that
    /// stopped being true on 2026-10-23 when round trips and re-lifting began
    /// to be charged once. Both are still shown, because both are true about
    /// the climb, and a climber looking at a bar for re-lifting is entitled to
    /// know whether it counted.
    static let caveat = "A weighted summary of five things Trace measures, not a measurement of energy. Round trips and re-lifting are two readings of the same movement, so only the worse of the two counts toward the total. The largest part of it is named so you can judge it yourself."
}
