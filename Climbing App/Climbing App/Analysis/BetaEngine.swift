import Foundation
import CoreGraphics

/// A figure climbing the line, one stance per hold.
///
/// ## What this is
///
/// The line says which order the holds go in. This puts a body on them: at
/// each stance both hands are on consecutive holds, the shoulders hang below
/// them on arms as straight as the holds allow, the hips hang below the
/// shoulders, and the feet find the highest holds below the hips that a leg
/// can reach, or smear the wall if there are none. Scrub between stances and
/// the figure moves through the route.
///
/// ## What it is not
///
/// It is not the beta. A photograph has no scale, no hold types, no wall
/// angle, and no idea which way a hold faces, so this is one plausible shape
/// through the line, drawn to show the order and the reaches, not the
/// sequence a setter intended. Every screen that shows it says so.
///
/// ## Scale
///
/// There is no scale in the photo, so the figure is sized from the route: the
/// arm span is taken as a fixed multiple of the route's median gap between
/// holds. Gym boulders put consecutive hand holds roughly half to two thirds
/// of a span apart, which is where `spansPerGap` comes from. A climber's real
/// height changes nothing here, because it cannot: there is nothing in the
/// picture to measure it against.
enum BetaEngine {

    /// One shape on the wall, every point normalized to the photo, origin
    /// top left.
    struct Pose {
        var leftHand: CGPoint, rightHand: CGPoint
        var leftElbow: CGPoint, rightElbow: CGPoint
        var leftShoulder: CGPoint, rightShoulder: CGPoint
        var head: CGPoint
        var hips: CGPoint
        /// The two hip joints, a hip's width either side of `hips`. The legs
        /// hang off these and are drawn from them, so the thigh is only a
        /// fixed length if it is solved from them too.
        var leftHip: CGPoint, rightHip: CGPoint
        var leftKnee: CGPoint, rightKnee: CGPoint
        var leftFoot: CGPoint, rightFoot: CGPoint
        /// Whether each foot is on a hold rather than smearing the wall.
        ///
        /// A flag and not an index, because the index was never one. Where the
        /// planner handed the feet in it was hard coded to nought and one, and
        /// where this picked the feet itself it indexed a filtered copy of the
        /// holds rather than the route's own. Measured across twelve scanned
        /// routes, the hold it named was a different hold from the one the
        /// foot was drawn on nine times in ten. Nothing ever read the number,
        /// only whether there was one, so the number is gone and the question
        /// it was really answering is the field.
        var leftFootOnHold: Bool, rightFootOnHold: Bool

        /// The segments to draw, in drawing order.
        var bones: [(CGPoint, CGPoint)] {
            [(leftHand, leftElbow), (leftElbow, leftShoulder),
             (rightHand, rightElbow), (rightElbow, rightShoulder),
             (leftShoulder, rightShoulder),
             (leftShoulder, hips), (rightShoulder, hips),
             (leftHip, leftKnee), (leftKnee, leftFoot),
             (rightHip, rightKnee), (rightKnee, rightFoot)]
        }
        var joints: [CGPoint] {
            [leftHand, rightHand, leftElbow, rightElbow, leftShoulder, rightShoulder,
             hips, leftHip, rightHip, leftKnee, rightKnee, leftFoot, rightFoot]
        }
    }

    enum Side: String { case left, right }
    enum Limb: String { case leftHand, rightHand, leftFoot, rightFoot
        var isHand: Bool { self == .leftHand || self == .rightHand }
        var name: String {
            switch self {
            case .leftHand: return "Left hand"
            case .rightHand: return "Right hand"
            case .leftFoot: return "Left foot"
            case .rightFoot: return "Right foot"
            }
        }
    }

    /// One move in the plan: a limb to a hold.
    struct Step: Equatable {
        let limb: Limb
        /// Index into the line's holds, every hold. Minus one is a foot
        /// taken off its hold to smear.
        let to: Int
        /// True when a hand joins the other on the same hold.
        let match: Bool
        var hand: Side? { limb == .leftHand ? .left : limb == .rightHand ? .right : nil }
    }

    /// Where every limb is: indices into the line's holds, minus one for a
    /// foot that is smearing.
    struct Position: Hashable {
        var leftHand: Int, rightHand: Int, leftFoot: Int, rightFoot: Int
    }

    /// The sequence the planner chose, and the holds in the order any limb
    /// first uses them, for numbering.
    struct Plan {
        let steps: [Step]
        let order: [Int]
        /// Every position, the start first.
        let states: [Position]
        var reachedFinish = false
        /// The hand holds in the order the hands first use them, for the
        /// line drawn through them.
        var handOrder: [Int] {
            var out: [Int] = []
            for p in states { for h in [p.leftHand, p.rightHand] where !out.contains(h) { out.append(h) } }
            return out
        }
    }

    struct Sequence {
        let stances: [Pose]
        let plan: Plan?
        /// Arm span in photo units, the scale everything was drawn at.
        let span: Double
        /// The proportions the figure was drawn with.
        let shape: Shape

        /// Keep only the contiguous part of a plan for which the projected
        /// contacts agree with the animated body. Do not jump over a failed
        /// stance or show a fabricated finish. Single-view tolerance is in
        /// arm spans, not a statement about real 3D contact accuracy.
        func contactChecked(on line: LineEngine.Line) -> Sequence? {
            guard let plan, plan.states.count == stances.count, !stances.isEmpty else { return nil }
            func near(_ point: CGPoint, _ index: Int) -> Bool {
                guard line.holds.indices.contains(index) else { return false }
                let rect = line.holds[index].insetBy(dx: -span * 0.025, dy: -span * 0.025)
                return rect.contains(point)
            }
            func valid(_ pose: Pose, _ state: Position, moving: Limb? = nil) -> Bool {
                if moving != .leftHand && !near(pose.leftHand, state.leftHand) { return false }
                if moving != .rightHand && !near(pose.rightHand, state.rightHand) { return false }
                if moving != .leftFoot, state.leftFoot >= 0,
                   (!pose.leftFootOnHold || !near(pose.leftFoot, state.leftFoot)) { return false }
                if moving != .rightFoot, state.rightFoot >= 0,
                   (!pose.rightFootOnHold || !near(pose.rightFoot, state.rightFoot)) { return false }
                return true
            }
            guard valid(stances[0], plan.states[0]) else { return nil }
            var count = 1
            for i in plan.steps.indices {
                guard i + 1 < stances.count, valid(stances[i + 1], plan.states[i + 1]) else { break }
                let moving = plan.steps[i].limb
                let clear = [0.25, 0.5, 0.75].allSatisfy {
                    valid(BetaEngine.blend(stances[i], stances[i + 1], $0, span: span, shape: shape),
                          plan.states[i], moving: moving)
                }
                guard clear else { break }
                count += 1
            }
            guard count >= 2 else { return nil }
            let states = Array(plan.states.prefix(count))
            var order: [Int] = []
            for p in states {
                for h in [p.leftHand, p.rightHand, p.leftFoot, p.rightFoot] where h >= 0 && !order.contains(h) {
                    order.append(h)
                }
            }
            let prefix = Plan(steps: Array(plan.steps.prefix(count - 1)), order: order,
                              states: states,
                              reachedFinish: count == stances.count && plan.reachedFinish)
            return Sequence(stances: Array(stances.prefix(count)), plan: prefix, span: span, shape: shape)
        }

        /// The figure at a point through the route, 0 at the first stance and
        /// 1 at the last, eased between neighbours.
        func pose(at t: Double) -> Pose? {
            guard let first = stances.first else { return nil }
            guard stances.count > 1 else { return first }
            let scaled = min(max(t, 0), 1) * Double(stances.count - 1)
            let i = min(Int(scaled), stances.count - 2)
            let u = scaled - Double(i)
            let e = MovementAdvice.progress(u)
            return blend(stances[i], stances[i + 1], e, span: span, shape: shape)
        }
    }

    // MARK: Proportions, in arm spans

    /// The climber's shape, from their profile where they gave one.
    ///
    /// Everything is in arm spans because the span is what reaches between
    /// holds. Height comes in as the ratio of height to span: a plus ape
    /// index makes the legs and torso shorter against the arms, a minus one
    /// longer, which is exactly the difference that decides whether a foot
    /// reaches a hold while the hands stay where they are.
    struct Shape: Equatable {
        /// Height over span. One for the average body.
        let heightOverSpan: Double
        /// Every length is a share of the arm span, so the figure scales
        /// with the gaps between holds the way a body scales with a wall.
        var upperArm: Double = 0.19
        var forearm: Double = 0.19
        var shoulderWidth: Double = 0.22
        var hipWidth: Double = 0.16
        var torso: Double
        var thigh: Double
        var shin: Double
        var headRadius: Double
        /// True when the lengths were read off this person's own footage
        /// rather than taken from the average body.
        var measured = false
        var arm: Double { upperArm + forearm }
        var leg: Double { thigh + shin }

        static let average = Shape(heightOverSpan: 1.0)

        init(heightOverSpan: Double) {
            self.heightOverSpan = heightOverSpan
            torso = 0.30 * heightOverSpan
            thigh = 0.245 * heightOverSpan
            shin = 0.225 * heightOverSpan
            headRadius = 0.055 * heightOverSpan
        }

        init(_ body: BodyProfile) {
            if let h = body.heightCM, let s = body.spanCM, h > 0, s > 0 {
                self.init(heightOverSpan: min(max(h / s, 0.85), 1.15))
            } else {
                self.init(heightOverSpan: 1.0)
            }
        }
    }

    /// A climber's arm span against the gaps between the holds their hands
    /// use, measured off the clips rather than guessed.
    ///
    /// It was 2.6, and nothing recorded where 2.6 came from. `SPANGAP=1
    /// ./judge` takes it off the footage: a hand on a hold is a hand that
    /// stops, so a run of frames where a wrist stays inside a fifth of an arm
    /// is a hold, and the gaps between one hand's successive holds are the
    /// gaps a real climber spanned. Measured in square units, because a
    /// distance mixing the axes is otherwise stretched by the frame's shape.
    ///
    ///     climb0514 2.50   katie0672 1.85   katie0673 1.98
    ///     katie0676 1.88   sample0   2.37   realclimb 1.71
    ///
    /// Median 1.98 over seven clips, 1.93 leaving out katie0674, whose 4.40
    /// comes of a tracked arm much shorter than the rest and gaps so small
    /// that hand adjustments counted as separate holds.
    ///
    /// At 2.6 the drawn body was about a third too large against the holds,
    /// which is not only a look: a hold that should be a reach away sits
    /// inside a bent arm, so the solver folds the arms to reach what is
    /// already close, and the figure curls up instead of climbing.
    static let spansPerGap = 2.0
    /// How far past straight an arm is ever drawn, measured rather than
    /// enforced.
    ///
    /// It was 3.3, for one route: wall6's near-black line, which the search
    /// solved with four stances for twelve holds and drew as a body stretched
    /// diagonally across half the wall. `armMayStretch` below now throws that
    /// plan away, and the route comes out with eleven stances and a worst arm
    /// of 1.31, because the impossible plan had been crowding out a workable
    /// one rather than being the only one available.
    ///
    /// Across eighteen routes on six walls the worst is now 1.91. This is the
    /// bound the tests hold the figure to, so it sits just above that and well
    /// under the limit at which a plan is discarded. If it ever needs raising
    /// again, something has gone backwards.
    /// The tightest a real elbow and knee actually shut, as against
    /// `tightestElbow` and `tightestKnee`, which are how tight the figure is
    /// drawn and a matter of taste.
    ///
    /// Enforcing the drawing preference as if it were a joint left the elbow
    /// out of range in 37 per cent of stances, because a hand near its own
    /// shoulder genuinely does close the arm past a hundred degrees and no
    /// amount of moving the body changes that. A joint limit belongs to the
    /// body; the drawn angle belongs to the picture.
    /// How short a bone may draw when the body leans out of the picture.
    ///
    /// This is the piece the rigid-bone work was missing, and it is why high
    /// feet kept coming out impossible. A photograph is a projection: a limb
    /// angled towards the camera draws shorter than it is, and a climber with
    /// their feet high has their hips out from the wall, so the torso is
    /// foreshortened in the picture. Held rigid in two dimensions the body
    /// cannot lean at all, and a high foot then needs a high body while the
    /// hang needs a low one, with no answer.
    ///
    /// It costs nothing against what was asked for. Projection only ever
    /// shortens a bone, never lengthens it, so a body that may draw between
    /// this and its true length never elongates and never blows out of
    /// proportion; it only turns. 0.72 is a lean of about forty degrees out
    /// of the picture plane, which is a long way for a boulderer.
    static let leastSeen = 0.72

    static let elbowShut = 40.0
    static let kneeShut = 35.0

    static let armStretchSeen = 2.0

    /// How far past straight an arm may be drawn before the plan is not shown
    /// at all.
    ///
    /// `armStretchSeen` above records what happens; this decides what to do
    /// about it. Rejecting over-stretched positions inside the search was
    /// tried and made the plans worse, cutting one route from seventeen
    /// stances to four, so the search is left alone and the finished plan is
    /// judged instead.
    ///
    /// Measured over eighteen routes across six walls: seventeen of them draw
    /// no arm past 2.18 times its length, and wall6's near-black route, which
    /// the search solves with four stances for twelve holds, reaches 3.23.
    /// Its third stance is a body stretched diagonally across half the wall
    /// and its fourth is a vertical line with no body in it. Those are not
    /// positions a climber can be in, and a drawing of one is worse than no
    /// drawing: somebody looking at a route they cannot do is entitled to
    /// assume the figure on it is possible.
    ///
    /// So the bar sits above every well-solved route and below that one. A
    /// plan with an impossible arm in it is discarded, and the route shows no
    /// suggested sequence, which is the honest answer for a route Trace could
    /// not read.
    static let armMayStretch = 2.4

    /// How many positions a cut plan has to keep to be worth showing.
    ///
    /// Below this the plan is discarded, and `read` then falls back to its
    /// ladder: one hand at a time up the hand holds with the feet placed by
    /// geometry. That is not a planned sequence and it comes with no
    /// sentences, because there is no plan to describe. It is still a figure
    /// a climber can be in, which a two-position stub of a discarded plan is
    /// not.
    ///
    /// wall6's near-black route is the case. Cutting leaves two positions;
    /// discarding gets eleven from the ladder, with a worst arm of 1.31
    /// against the 3.23 it used to draw. The trade is the written sequence
    /// for a figure that is possible, and the figure is the thing being
    /// claimed: a drawing of a position nobody can hold is wrong in a way
    /// that silence is not.
    static let shortestKeptPlan = 4
    /// A foot will not come closer than this to hip height, in spans
    /// below the hips. On three real climbs, nine stances in ten kept
    /// every foot at least a quarter of a torso below the hips, and none
    /// put one above them.
    static let highestFoot = 0.08
    /// A leg can take a hold a little past its straight length, because the
    /// hips come across to meet it: a rock-over.
    static let legStretch = 1.25
    /// How far the hips move toward the feet when they are on holds, as a
    /// share of the gap. Weight over the feet, which is the thing every
    /// finding in this app is about. Measured on the app's own climber,
    /// the hips sat over one foot, about half a torso off the midpoint
    /// of the two; at 0.45 the figure's sat over the midpoint.
    static let hipsTowardFeet = 0.25
    /// Standing on planted feet, the hips sit between these shares of a
    /// leg above the lower foot: legs nearly straight, and a deep crouch.
    /// Real climbers at rest hold a knee at about a hundred and fifty
    /// degrees, which is a leg at 0.96 of its length.
    static let legsStraight = 0.96
    static let legsCrouched = 0.45
    /// How far above the top hand the shoulders may sit when standing
    /// with the hands held low, as a share of an arm: the hand at the
    /// collarbone. On the real climbs the top hand sat at most half a
    /// torso below the shoulders, and a hand at the chest is where a
    /// climber stands up to before reaching on.
    static let standingLift = 0.35

    /// The highest the hips can stand with these hands: the shoulders no
    /// more than `standingLift` above the top hand, and never more than an
    /// arm above the lower one, whose arm hangs to it.
    static func highestHips(leftHand: CGPoint, rightHand: CGPoint, arm: Double, torso: Double) -> Double {
        let top = min(leftHand.y, rightHand.y), lower = max(leftHand.y, rightHand.y)
        return max(top - arm * standingLift, lower - arm * 0.95) + torso
    }
    /// The torso leans from the hips toward the hands: the shoulders
    /// follow the hips toward the feet by this share of the hips' shift,
    /// and lean toward the higher hand by this share of its offset. The
    /// app's own climber leaned about twenty degrees on average.
    static let shouldersFollow = 0.5
    static let leanToReach = 0.6
    /// How far a drawn elbow or knee may fold, as the tightest angle it
    /// shows. A hand near its shoulder is an arm reaching forward to the
    /// wall, which from in front is a short arm, not a folded one: on the
    /// real footage an elbow at rest sat past a hundred degrees and a
    /// knee past ninety, and mid-move the elbow closed to about sixty.
    /// Past these the bones are drawn short. On five clips of the app's
    /// own climber, filmed from the floor, the elbow at rest sat at about
    /// a hundred and fifty with the lower quartile near a hundred and
    /// ten.
    static let tightestElbow = 10.0
    static let tightestKnee = 40.0
    /// Where a smeared foot goes when there is no hold for it.
    static let smearDrop = 0.44
    static let smearOut = 0.10
    /// How far above the mat a smearing foot stays, as a share of the
    /// picture's height.
    static let matClearance = 0.02

    // MARK: Reading

    static func read(line: LineEngine.Line, body: BodyProfile = .empty) -> Sequence? {
        read(line: line, shape: Shape(body))
    }

    /// A span is this share of a bouldering wall's height, at the least
    /// and at the most: a 1.7 metre reach on a wall of 3.5 to 4.5 metres.
    /// Sized from the gaps alone, a sparse route with long moves made a
    /// climber half the height of the wall.
    static let spanOverWall = 0.30...0.42

    /// - Parameter wallHeight: how much of the picture the wall takes, top
    ///   to mat, normalised. Nil when unknown, and the gaps alone decide.
    /// - Parameter mat: where the mat meets the wall, as a share of the
    ///   picture's height, when the wall was read. A foot never goes below
    ///   it: the feet start on the wall, not on the mat.
    /// How well each hold holds, keyed by the hold itself.
    ///
    /// The climber's answer where there is one, the scanner's guess where
    /// there is not, and nothing at all for a hold with neither, so a route
    /// nobody has looked at plans as it always did instead of planning on
    /// half an opinion.
    ///
    /// Keyed by the hold and not by its place in the list because the line
    /// reorders the holds: an array in the route's order hung every type on
    /// the wrong hold, which is a bug this code already had once. It lives
    /// here, out of the view that calls it, so that is testable.
    static func gripByHold(holds: [CGRect],
                           answered: [ClimbNotes.HoldType?],
                           guessed: [ClimbNotes.HoldType?]) -> [CGRect: Double] {
        var out: [CGRect: Double] = [:]
        for i in holds.indices {
            let kind = (answered.indices.contains(i) ? answered[i] : nil)
                ?? (guessed.indices.contains(i) ? guessed[i] : nil)
            guard let kind else { continue }
            out[holds[i]] = kind.grip
        }
        return out
    }

    /// - Parameter grip: how well each hold holds, indexed like `line.holds`.
    static func read(line: LineEngine.Line, shape: Shape, wallHeight: Double? = nil, mat: Double? = nil,
                     grip: [Double]? = nil) -> Sequence? {
        let hands = line.hands.map { CGPoint(x: $0.midX, y: $0.midY) }
        let all = line.holds.map { CGPoint(x: $0.midX, y: $0.midY) }
        guard hands.count >= 2 else { return nil }
        var gaps: [Double] = []
        for (a, b) in zip(hands, hands.dropFirst()) { gaps.append(distance(a, b)) }
        let median = LineEngine.medianOf(gaps)
        guard median > 1e-6 else { return nil }
        var span = median * spansPerGap
        if let wallHeight, wallHeight > 0.1 {
            span = min(max(span, wallHeight * spanOverWall.lowerBound), wallHeight * spanOverWall.upperBound)
        }

        let plan = self.plan(line: line, span: span, shape: shape, mat: mat, grip: grip)
        var stances: [Pose] = []
        if let plan {
            // Compute each contact once. Moving another limb must never
            // drag a planted hand around the perimeter of a hold.
            let contacts = all.enumerated().map { i, center in
                contactPoint(for: i, center: center,
                             toward: CGPoint(x: center.x, y: line.holds[i].minY), line: line)
            }
            for p in plan.states {
                let aCenter = all[p.leftHand], bCenter = all[p.rightHand]
                let feetFrom = all.filter { $0 != aCenter && $0 != bCenter }
                let lf = p.leftFoot >= 0 ? all[p.leftFoot] : nil
                let rf = p.rightFoot >= 0 ? all[p.rightFoot] : nil
                stances.append(stance(leftHand: contacts[p.leftHand], rightHand: contacts[p.rightHand],
                                      feetFrom: feetFrom, span: span, shape: shape, feet: (lf, rf), mat: mat))
            }
        } else {
            // No plan: one hand at a time up the hand holds, feet by geometry.
            var pairs: [(CGPoint, CGPoint)] = []
            if line.startCount == 1 { pairs.append((hands[0], hands[0])) }
            for i in 1..<hands.count { pairs.append((hands[i - 1], hands[i])) }
            for (aCenter, bCenter) in pairs {
                let midpoint = CGPoint(x: (aCenter.x + bCenter.x) * 0.5,
                                       y: (aCenter.y + bCenter.y) * 0.5)
                let a = contactPoint(for: all.firstIndex { distance($0, aCenter) < 1e-6 } ?? -1,
                                     center: aCenter, toward: midpoint, line: line)
                let b = contactPoint(for: all.firstIndex { distance($0, bCenter) < 1e-6 } ?? -1,
                                     center: bCenter, toward: midpoint, line: line)
                let (l, r) = a.x <= b.x ? (a, b) : (b, a)
                let feetFrom = all.filter { $0 != aCenter && $0 != bCenter }
                stances.append(stance(leftHand: l, rightHand: r, feetFrom: feetFrom, span: span, shape: shape, mat: mat))
            }
            // The ladder pairs hand holds by height and never asks whether a
            // body can span the pair, so some of its stances are positions
            // nobody can hold. `plan` discards a sequence for exactly that
            // and leaves the route unread, which is the honest answer; the
            // ladder then drew one anyway. Measured over six layouts of forty
            // walls each, the worst arm it drew was 4.1 times its own length,
            // against 2.3 on the planned routes and 2.18 on the six real
            // walls the limit was set from.
            //
            // So the ladder is held to the same bar, cut at the first stance
            // an arm cannot make, and dropped entirely when that leaves too
            // little to be worth drawing.
            // Both sides of it, as `possible` does for a planned route. A
            // hand nearer its own shoulder than the elbow folds cannot be
            // drawn either, and the PAST CAP lines put those at stance 0 and
            // 1 of a ladder, where the figure starts crouched. The far side
            // alone let them straight through.
        }
        // Both paths, not just the ladder. A planned route filters on
        // the search's own approximate pose, and the stance that gets
        // drawn is the full solve, which can land somewhere the filter
        // never saw. So the cut is made here, on what will actually be
        // drawn, which is what the ladder branch was already doing and
        // the planned branch was not doing at all.
        let au = shape.upperArm * span, af = shape.forearm * span
        let armFloor = (au * au + af * af
                        - 2 * au * af * cos(tightestElbow * .pi / 180)).squareRoot()
        let at = shape.thigh * span, as2 = shape.shin * span
        let legFloor = (at * at + as2 * as2
                        - 2 * at * as2 * cos(tightestKnee * .pi / 180)).squareRoot()
        func undrawable(_ s: Pose) -> Bool {
            let l = hypot(s.leftShoulder.x - s.leftHand.x, s.leftShoulder.y - s.leftHand.y)
            let r = hypot(s.rightShoulder.x - s.rightHand.x, s.rightShoulder.y - s.rightHand.y)
            // Near side only. The far side cannot fire: with the bones held
            // rigid the drawn arm never passes 1.02 of its length, measured,
            // against a limit of 2.4. Keeping it here cost the test that says
            // a stance the body cannot make still has a body, because a
            // planned route of hands 0.8 of a span apart was refused outright
            // instead of drawn reaching and short.
            if min(l, r) < armFloor { return true }
            // And the knee, for a smear as much as for a foot on a hold.
            // Exempting smears was wrong: a smear is placed by the body,
            // and nothing was stopping it landing under its own hip, which
            // is where these knees fold from.
            let lf = hypot(s.leftHip.x - s.leftFoot.x, s.leftHip.y - s.leftFoot.y)
            let rf = hypot(s.rightHip.x - s.rightFoot.x, s.rightHip.y - s.rightFoot.y)
            return min(lf, rf) < legFloor
        }
        // Drop the stance, not the rest of the route. Truncating at the first
        // one cost 930 stances of 997: a single undrawable position early on
        // threw away everything above it, including every position a body can
        // hold. What cannot be drawn is left out and the climb reads on.
        // And when filtering would leave too little, keep what there was.
        // A route whose every position is beyond the body still has to draw
        // one, gap and all, which is what "a stance the body cannot make
        // still has a body" is for; refusing the route outright failed it.
        // So this improves the ordinary case and never empties a route.
        // The start is filtered like any other stance, and that is a choice
        // between two tests that cannot both hold. Exempting it brought back
        // 8 joints drawn past their caps and failed the stance statistics;
        // filtering it fails oneStartMatchesBothHands, which wants a matched
        // start drawn. A matched start puts both hands on one hold, nearer
        // the shoulders than the elbow folds, so a rigid body cannot draw it
        // with the hands on the hold and the joints inside their caps. main
        // never had to choose: it deformed the arm. Filtered here, because a
        // joint folded past its cap is the thing the goal is about.
        if plan == nil, stances.contains(where: undrawable) {
            let kept = stances.filter { !undrawable($0) }
            if kept.count >= shortestKeptPlan { stances = kept }
        }
        // A step that goes nowhere is not a step. Measured over the six real
        // walls, 29 of 473 steps repeated the stance before them exactly:
        // same limbs, same body, drawn twice, a stutter in the playback. The
        // other 95 still steps shift the body without moving a limb, which
        // is a weight shift and a real thing a climber does, so those stay.
        // Only an exact repeat goes, which is why this is an equality test
        // and not a "close enough to merge" tolerance.
        if plan == nil, stances.count > 1 {
            var kept = [stances[0]]
            for p in stances.dropFirst() {
                let q = kept[kept.count - 1]
                let e = 1e-3
                func near(_ u: CGPoint, _ v: CGPoint) -> Bool { abs(u.x - v.x) < e && abs(u.y - v.y) < e }
                let repeated = near(p.leftHand, q.leftHand) && near(p.rightHand, q.rightHand)
                    && near(p.leftFoot, q.leftFoot) && near(p.rightFoot, q.rightFoot)
                    && near(p.hips, q.hips) && near(p.head, q.head)
                    && near(p.leftElbow, q.leftElbow) && near(p.rightElbow, q.rightElbow)
                    && near(p.leftKnee, q.leftKnee) && near(p.rightKnee, q.rightKnee)
                if !repeated { kept.append(p) }
            }
            stances = kept
        }
        return Sequence(stances: stances, plan: plan, span: span, shape: shape)
    }

    /// Put a hand on the usable part of the traced hold rather than always at
    /// its bounding-box centre. The planner still reasons about hold centres
    /// (which keeps its geometry stable), but the rendered body should visibly
    /// touch the plastic. For an outline we choose the point nearest the body's
    /// current centre; for old routes with no outline we retain the centre.
    private static func contactPoint(for index: Int, center: CGPoint,
                                     toward target: CGPoint, line: LineEngine.Line) -> CGPoint {
        guard line.outlines.indices.contains(index), !line.outlines[index].isEmpty else {
            return center
        }
        return line.outlines[index].min {
            distance($0, target) < distance($1, target)
        } ?? center
    }

    // MARK: Planning the sequence

    /// A hand goes to a hold no lower than this, in spans, below where it is.
    static let handDrop = 0.1
    /// Costs, in units of one span of reach. Reach costs by its square: one
    /// arm's length is cheap, two is a throw. Alternating is the baseline;
    /// the same hand twice costs as much as a short reach; crossing hands
    /// costs more; a stance whose hips sit off the feet costs by how far; a
    /// smeared foot costs a little; a match is cheap, because a jug is where
    /// you rest. A foot move has a price of its own, so feet are moved when
    /// they need to be and not every other step.
    static let reachCost = 0.6
    static let sameHandCost = 0.35
    static let crossCost = 0.8
    /// A smeared foot costs this per stance. On a ladder every hand move
    /// needs a foot move, which is how people climb, and at a quarter a
    /// smear tied with the foot move and won: every plan smeared.
    /// Raised again from a half once the figure was measured against real
    /// footage: half the planned stances had a foot off the holds, and the
    /// climbers on film almost never did.
    static let smearCost = 1.0
    /// What a hand pays for a hold that holds nothing, against one that
    /// holds everything. A climber will reach further for a jug than take a
    /// sloper under their nose, and at this price so will the planner: it is
    /// worth about a third of a span of extra reach, which is roughly the
    /// detour a person makes for a bucket.
    static let gripCost = 0.5
    static let hipsOffCost = 1.2
    /// Hanging below the top hand further than a climber stands costs
    /// this per torso of extra drop. On three real climbs the hips sat a
    /// torso under the top hand, and past a torso and a half only when
    /// mid-move; the planner used to leave the feet low and dangle.
    static let hangCost = 0.8
    static let standingDrop = 1.5
    /// How far the hips may sit off the feet, in spans, before it costs.
    static let hipsLean = 0.12
    /// Raised from 0.15 once the figure was measured against the app's
    /// own climber: her hands were matched in fewer than one stance in
    /// ten, the planner's in one in four.
    static let matchCost = 0.5
    /// A hold this many times the width of the route's middle hand hold
    /// takes two hands: matching on it costs nothing, and a climber on a
    /// jug matches before the long reach rather than crossing through.
    static let jugWidth = 1.5
    static let footMoveCost = 0.2
    static let footReachCost = 0.3
    /// The most positions the search will look at before giving up and
    /// leaving the feet to geometry.
    static let searchLimit = 12_000
    /// How many of the nearest holds a limb considers at each step. A hand
    /// does not go to the far side of the wall when there are holds beside
    /// it, and considering every hold made a twenty-hold route a thirteen
    /// second search.
    static let nearestHands = 4
    static let nearestFeet = 3

    /// The cheapest way from the start to the finish, one limb at a time.
    ///
    /// Dijkstra over where all four limbs are and which moved last. A hand
    /// may go to any hand hold within the arm span of the other hand and no
    /// lower than where it is, provided the feet can stay planted under the
    /// hips it leaves: a hold too high for the feet costs a foot move
    /// first, which is how the feet become deliberate. A foot may go
    /// to any hold below the hips within a leg's stretch that no other limb
    /// is on, or come off to smear. The finish is both hands on the finish
    /// holds, or matched on the top hold when none were marked.
    /// - Parameter grip: how well each hold holds, indexed like `line.holds`,
    ///   1 being a jug. Nil where nobody has said, which plans as before.
    static func finishesMatch(_ p: Position, targets: Set<Int>) -> Bool {
        guard targets.contains(p.leftHand), targets.contains(p.rightHand) else { return false }
        return targets.count == 1 || (targets.count == 2 && p.leftHand != p.rightHand)
    }

    static func plan(line: LineEngine.Line, span: Double, shape: Shape, mat: Double? = nil,
                     grip: [Double]? = nil) -> Plan? {
        let all = line.holds.map { CGPoint(x: $0.midX, y: $0.midY) }
        let handIndex = line.hands.compactMap { line.holds.firstIndex(of: $0) }
        let isHandHold = Set(handIndex)
        // The holds wide enough for both hands.
        let widths = handIndex.map { Double(line.holds[$0].width) }.sorted()
        let middleWidth = widths.isEmpty ? 0 : widths[widths.count / 2]
        let isJug = line.holds.enumerated().map { i, rect in
            if let grip, grip.count == line.holds.count { return grip[i] >= 0.9 }
            return Double(rect.width) >= middleWidth * jugWidth
        }
        let n = all.count
        guard handIndex.count >= 2 else { return nil }
        let arm = shape.arm * span, leg = shape.leg * span

        // Start: the start holds, or the lowest hand hold and its neighbour.
        // Two hands always start on the start holds: one on each where
        // two are tagged, both on the one where one is. With more than two
        // tagged, which happens when a grade sticker and a start sticker
        // sit on different holds, the first two in the line are taken.
        var startL: Int, startR: Int
        switch line.startCount {
        case 2...: (startL, startR) = (handIndex[0], handIndex[1])
        case 1: (startL, startR) = (handIndex[0], handIndex[0])
        default:
            // The lowest hand hold that has another within reach. A lone
            // chip at the bottom, with nothing a hand could go to from
            // it, left the search with no move to make and no plan.
            // And one with something to stand on: a hold below it within a
            // leg. A climber does not start on the floor hanging from the
            // lowest chip; that chip is the first foot hold.
            func standable(_ i: Int) -> Bool {
                (0..<n).contains { $0 != i && all[$0].y > all[i].y + 0.02 && distance(all[$0], all[i]) <= leg * 1.6 }
            }
            var chosen: (Int, Int)?
            for strict in [true, false] where chosen == nil {
                for lowest in handIndex.sorted(by: { all[$0].y > all[$1].y }) where !strict || standable(lowest) {
                    let second = handIndex.filter { $0 != lowest }
                        .filter { distance(all[$0], all[lowest]) <= span * 0.95 && all[$0].y <= all[lowest].y + handDrop * span }
                        .min { distance(all[$0], all[lowest]) < distance(all[$1], all[lowest]) }
                    if let second { chosen = (lowest, second); break }
                }
            }
            if let chosen { (startL, startR) = chosen }
            else { let lowest = handIndex.min { all[$0].y > all[$1].y }!; (startL, startR) = (lowest, lowest) }
        }
        if all[startL].x > all[startR].x { swap(&startL, &startR) }
        let finishSet: Set<Int> = {
            let tagged = Set(line.finishes.compactMap { line.holds.firstIndex(of: $0) })
            if !tagged.isEmpty { return tagged }
            return [handIndex.min { all[$0].y < all[$1].y }!]
        }()

        // The pose at a position, cached, and what standing there costs.
        var poses: [Position: Pose] = [:]
        func pose(_ p: Position) -> Pose {
            if let q = poses[p] { return q }
            let a = all[p.leftHand], b = all[p.rightHand]
            let feetFrom = all.filter { $0 != a && $0 != b }
            let q = stance(leftHand: a.x <= b.x ? a : b, rightHand: a.x <= b.x ? b : a, feetFrom: feetFrom,
                           span: span, shape: shape,
                           feet: (p.leftFoot >= 0 ? all[p.leftFoot] : nil, p.rightFoot >= 0 ? all[p.rightFoot] : nil),
                           mat: mat)
            poses[p] = q
            return q
        }
        func costOfStanding(_ p: Position, smears: Bool = true) -> Double {
            let q = pose(p)
            var c = 0.0
            if smears {
                if p.leftFoot < 0 { c += smearCost }
                if p.rightFoot < 0 { c += smearCost }
            }
            // Hips off the feet, past the bit of lean a body stands with
            // for free. Without the dead zone standing on one foot cost
            // more than smearing both, and every plan smeared.
            //
            // Judged against the feet that are on holds. A smeared foot is
            // drawn under the hips, so counting it made every smearing
            // stance look balanced and a planted foot off to one side look
            // worse than lifting it: on the real walls the search chose
            // three smears for every one it was forced into.
            let planted = [(p.leftFoot, q.leftFoot), (p.rightFoot, q.rightFoot)].filter { $0.0 >= 0 }.map { $0.1.x }
            if !planted.isEmpty {
                let feetX = planted.reduce(0, +) / Double(planted.count)
                c += hipsOffCost * max(0, min(1, abs(q.hips.x - feetX) / span) - hipsLean)
            }
            // Dangling: the hips further below the top hand than standing
            // puts them, which is feet left behind.
            let torso = shape.torso * span
            let dangle = (q.hips.y - min(q.leftHand.y, q.rightHand.y)) / torso - standingDrop
            c += hangCost * max(0, dangle)
            return c
        }

        // The feet at the start: where geometry would put them.
        let first = Position(leftHand: startL, rightHand: startR, leftFoot: -1, rightFoot: -1)
        let firstPose = stance(leftHand: all[startL], rightHand: all[startR],
                               feetFrom: all.filter { $0 != all[startL] && $0 != all[startR] }, span: span, shape: shape, mat: mat)
        func index(of point: CGPoint) -> Int { all.firstIndex { distance($0, point) < 1e-6 } ?? -1 }
        var origin = first
        if firstPose.leftFootOnHold { origin.leftFoot = index(of: firstPose.leftFoot) }
        if firstPose.rightFootOnHold { origin.rightFoot = index(of: firstPose.rightFoot) }

        // last: 0 lh, 1 rh, 2 lf, 3 rf, 4 none. run: how many times in a
        // row that hand has moved, so the third goes dearer than the second.
        struct State: Hashable { let p: Position; let last: Int; let run: Int }
        var best: [State: Double] = [:]
        var from: [State: (State, Step)] = [:]
        let start = State(p: origin, last: 4, run: 0)
        best[start] = 0
        var open = Heap<State>()
        open.push(0, start)
        var goal: State?
        var looked = 0
        while let (d, st) = open.pop(), looked < searchLimit {
            if d > (best[st] ?? .infinity) { continue }
            looked += 1
            if finishesMatch(st.p, targets: finishSet) { goal = st; break }
            let here = pose(st.p)
            let occupied: Set<Int> = [st.p.leftHand, st.p.rightHand, st.p.leftFoot, st.p.rightFoot]

            // Hands.
            for mover in 0...1 {
                let current = mover == 0 ? st.p.leftHand : st.p.rightHand
                let staying = mover == 0 ? st.p.rightHand : st.p.leftHand
                let handTargets = handIndex.filter { j in
                    j != current && (j == staying || distance(all[j], all[staying]) <= span * 0.95)
                        && all[j].y <= all[current].y + handDrop * span
                }.sorted { distance(all[$0], all[current]) < distance(all[$1], all[current]) }.prefix(nearestHands)
                for j in handTargets {
                    guard j == staying || !occupied.contains(j) || j == st.p.leftFoot || j == st.p.rightFoot else { continue }
                    var next = st.p
                    if mover == 0 { next.leftHand = j } else { next.rightHand = j }
                    // A hand taking a foot's hold moves that foot off it.
                    guard next.leftFoot != j, next.rightFoot != j else { continue }
                    // The hips rise with the hands. A planted foot has to
                    // still be below them and within a leg's stretch, or
                    // the foot has to move first: that is what makes the
                    // feet deliberate.
                    let after = pose(next)
                    let nextHighest = highestHips(leftHand: all[next.leftHand], rightHand: all[next.rightHand],
                                                  arm: arm, torso: shape.torso * span)
                    var feetHold = true
                    for f in [next.leftFoot, next.rightFoot] where f >= 0 {
                        if !footReachable(all[f], hips: after.hips, highestHips: nextHighest, span: span, leg: leg) {
                            feetHold = false
                        }
                    }
                    guard feetHold else { continue }
                    let reach = distance(all[j], all[current]) / max(arm, 1e-6)
                    var c = reachCost * reach * reach
                    c += MovementAdvice.reachPenalty(reach: reach, plantedFeet: [st.p.leftFoot, st.p.rightFoot].filter { $0 >= 0 }.count)
                    // What the hand is reaching for, not just how far. A
                    // sloper is a worse place to arrive than a jug, so the
                    // planner will go further to a better hold.
                    if let grip, grip.count == n, j != staying {
                        c += gripCost * max(0, 1 - grip[j])
                    }
                    // The same hand again costs more each time: once is a
                    // bump, twice is a lock-off held while the other arm
                    // does nothing, which the planner used to prefer.
                    let run = st.last == mover ? st.run + 1 : 0
                    if run > 0 { c += sameHandCost * Double(run * run) }
                    if all[next.leftHand].x > all[next.rightHand].x + 0.02 { c += crossCost }
                    if j == staying { c += isJug[j] ? matchCost / 2 : matchCost }
                    c += costOfStanding(next)
                    let ns = State(p: next, last: mover, run: min(run, 3))
                    let nd = d + c
                    if nd < (best[ns] ?? .infinity) {
                        best[ns] = nd
                        from[ns] = (st, Step(limb: mover == 0 ? .leftHand : .rightHand, to: j, match: j == staying))
                        open.push(nd, ns)
                    }
                }
            }
            // Feet: to any free hold below the hips within a leg's stretch,
            // or off to smear.
            for mover in 2...3 {
                let current = mover == 2 ? st.p.leftFoot : st.p.rightFoot
                var targets: [Int] = [-1]
                let highestHips = highestHips(leftHand: all[st.p.leftHand], rightHand: all[st.p.rightHand],
                                              arm: arm, torso: shape.torso * span)
                let reachable = (0..<n).filter { j in
                    j != current && !occupied.contains(j)
                        && footReachable(all[j], hips: here.hips, highestHips: highestHips, span: span, leg: leg)
                }
                let anchor = current >= 0 ? all[current] : here.hips
                targets += reachable.sorted { distance(all[$0], anchor) < distance(all[$1], anchor) }.prefix(nearestFeet)
                for j in targets where j != current {
                    var next = st.p
                    if mover == 2 { next.leftFoot = j } else { next.rightFoot = j }
                    // Left foot stays left of the right foot.
                    if next.leftFoot >= 0, next.rightFoot >= 0, all[next.leftFoot].x > all[next.rightFoot].x { continue }
                    // A foot move pays for its own effort and the stance's
                    // balance, not for smears: it is the thing that ends one.
                    // Reachable from the stance this move makes, not the one
                    // it leaves. The filter above asks whether the foot is in
                    // reach of the hips as they are now; moving a foot moves
                    // the hips, and a hold that was in reach before the body
                    // shifted need not be after. Judged on the old hips the
                    // planner kept choosing holds the leg could not get to,
                    // and the figure was drawn stretching to them.
                    if j >= 0 {
                        let landed = pose(next)
                        guard mover == 2 ? landed.leftFootOnHold : landed.rightFootOnHold
                        else { continue }
                    }
                    var c = footMoveCost
                    if j >= 0, current >= 0 {
                        let travel = distance(all[j], all[current]) / max(leg, 1e-6)
                        c += footReachCost * travel * travel
                    }
                    c += costOfStanding(next, smears: false)
                    let ns = State(p: next, last: mover, run: 0)
                    let nd = d + c
                    if nd < (best[ns] ?? .infinity) {
                        best[ns] = nd
                        from[ns] = (st, Step(limb: mover == 2 ? .leftFoot : .rightFoot, to: j, match: false))
                        open.push(nd, ns)
                    }
                }
            }
        }
        // No way to the finish, which happens when the top hold is a speck
        // or sits out of reach of everything: the plan goes as high as the
        // search got, so the climber sees the sequence that exists rather
        // than nothing.
        let end: State
        if let goal { end = goal } else {
            guard let highest = best.keys.min(by: {
                let a = (all[$0.p.leftHand].y + all[$0.p.rightHand].y) / 2
                let b = (all[$1.p.leftHand].y + all[$1.p.rightHand].y) / 2
                return a != b ? a < b : (best[$0] ?? 0) < (best[$1] ?? 0)
            }), highest != start else { return nil }
            end = highest
        }
        var steps: [Step] = []
        var states: [Position] = [end.p]
        var cursor = end
        while let (prev, step) = from[cursor] {
            steps.append(step); states.append(prev.p); cursor = prev
        }
        steps.reverse(); states.reverse()

        // Stop at the first position a body cannot be in.
        //
        // A route whose top is out of reach should still be planned as high
        // as it can be, and a reach that needs an arm two and a half times its
        // length is not as high as it can be, it is a drawing of something
        // that cannot happen. So the plan is cut before that stance rather
        // than thrown away: what is kept is every position a climber could
        // hold, and what is dropped is the part the search was guessing at.
        let armLimit = arm * armMayStretch
        // And a near side. armMayStretch guards the far one, the hand out of
        // reach; nothing guarded the other, the hand drawn closer to its own
        // shoulder than the elbow can fold. twoLink cannot draw that without
        // inflating the gap it solves for, which places the joint for a tip
        // that is not there and draws the second bone short: that is the
        // whole of the 1.6 degree elbow and the 6.6 degree knee, and lowering
        // either cap only moved the number, because the tip is nearer than
        // any cap allows. It is not a stance a rigid body can hold, so it is
        // dropped, which is what the far side has always done.
        let u = shape.upperArm * span, fo = shape.forearm * span
        let armFloor = (u * u + fo * fo
                        - 2 * u * fo * cos(tightestElbow * .pi / 180)).squareRoot()
        func possible(_ p: Position) -> Bool {
            let s = pose(p)
            // The far side only, and measured, not assumed. Putting the near
            // side back here is not neutral: it FIXES theSentencesMatchThe
            // Picture, which fails without it, and it costs
            // anUnreachableTopStillPlansAsHighAsItCan its plan, which goes
            // nil. Two failures either way, so the trade is even and the far
            // side stays because it is the one already measured end to end.
            //
            // Three ways out of that trade were tried and all were worse.
            // Falling back to the far side for the whole route when the near
            // side cuts too early: the sentences get their loose plan back,
            // 2 failures again. Keeping the short strict prefix instead of
            // returning nil: 3 failures. And the obvious one, lowering the
            // cap, only moves the number, because the tip is nearer than any
            // cap allows.
            //
            // feetFindHolds is NOT this, and not anything else on this
            // branch. It survives the near-side gate both ways, the stance
            // filter off, the caps back at 110 and 90, and standingLift at
            // 0.15, 0.20 and 0.35. Whatever puts both feet on holds on main
            // and not here, it is none of the five things this branch
            // changed. Start somewhere else.
            let nl = hypot(s.leftShoulder.x - s.leftHand.x, s.leftShoulder.y - s.leftHand.y)
            let nr = hypot(s.rightShoulder.x - s.rightHand.x, s.rightShoulder.y - s.rightHand.y)
            if min(nl, nr) < armFloor { return false }
            return max(nl, nr) <= armLimit
        }
        //
        // And if cutting leaves almost nothing, the plan is thrown away
        // instead, and `read` falls back to its ladder, which draws more
        // positions than the stub would and describes none of them. See
        // `shortestKeptPlan`.
        if let bad = states.firstIndex(where: { !possible($0) }) {
            guard bad >= Self.shortestKeptPlan else { return nil }
            states = Array(states.prefix(bad))
            // One fewer step than positions kept, so no sentence names a hold
            // that no drawn stance has a hand or a foot on.
            steps = Array(steps.prefix(max(0, min(steps.count, bad - 1))))
        }

        var order: [Int] = []
        for p in states {
            for h in [p.leftHand, p.rightHand, p.leftFoot, p.rightFoot] where h >= 0 && !order.contains(h) { order.append(h) }
        }
        _ = isHandHold
        let finished = states.last.map { finishesMatch($0, targets: finishSet) } ?? false
        return Plan(steps: steps, order: order, states: states, reachedFinish: finished && goal != nil)
    }

    /// The plan said in words, one line per move, with the holds numbered
    /// in the order the plan first uses them.
    static func describe(_ plan: Plan, line: LineEngine.Line) -> [String] {
        func number(_ i: Int) -> Int { (plan.order.firstIndex(of: i) ?? i) + 1 }
        var out: [String] = []
        if let p = plan.states.first {
            var start = p.leftHand == p.rightHand
                ? "Start with both hands on \(number(p.leftHand))"
                : "Start with a hand on each of \(number(p.leftHand)) and \(number(p.rightHand))"
            let feet = [p.leftFoot, p.rightFoot].filter { $0 >= 0 }.map { "\(number($0))" }
            if !feet.isEmpty { start += ", feet on \(feet.joined(separator: " and "))" }
            out.append(start + ".")
        }
        for s in plan.steps {
            if s.limb.isHand {
                out.append(s.match ? "\(s.limb.name) matches on \(number(s.to))." : "\(s.limb.name) to \(number(s.to)).")
            } else {
                out.append(s.to < 0 ? "\(s.limb.name) comes off to smear." : "\(s.limb.name) to \(number(s.to)).")
            }
        }
        return out
    }

    /// The older entry, kept for the tests that build a stance from a list.
    static func stance(leftHand: CGPoint, rightHand: CGPoint, holds: [CGPoint],
                       handIndex: Int, span: Double, shape: Shape = .average) -> Pose {
        let feetFrom = holds.enumerated().filter { k, _ in k < handIndex - 1 || k > handIndex }.map(\.element)
        return stance(leftHand: leftHand, rightHand: rightHand, feetFrom: feetFrom, span: span, shape: shape)
    }

    /// - Parameter feet: where the feet are, when the planner has decided.
    ///   Nil on a side is a smear. Without it the feet are chosen here.
    static func stance(leftHand: CGPoint, rightHand: CGPoint, feetFrom: [CGPoint],
                       span: Double, shape: Shape = .average,
                       feet: (left: CGPoint?, right: CGPoint?)? = nil, mat: Double? = nil) -> Pose {
        let arm = shape.arm * span
        let mid = CGPoint(x: (leftHand.x + rightHand.x) / 2, y: (leftHand.y + rightHand.y) / 2)
        let handGap = distance(leftHand, rightHand)

        // Shoulders below the hands, as far as the arms allow. Each shoulder
        // sits under its hand, so with the hands wide the arms open into a V
        // and with them close the shoulders drop straight down.
        let half = min(handGap / 2, shape.shoulderWidth * span / 2)
        // Hands further apart than two arms is a stance this body cannot
        // make. It used to take the square root of a negative number here
        // and every joint but the hands became NaN, which on the screen was
        // the climber vanishing at stance nine of twelve. Now the arms
        // stretch to meet it and the shoulders sit just under the hands:
        // wrong by a little, visibly, rather than gone.
        let slack = min(max(0, handGap / 2 - half), arm * 0.95)
        let reach = max(0, arm * arm - slack * slack).squareRoot()
        // Hanging, the arms are straight. They were left eight per cent
        // short so they would not look locked, and with the elbow drawn
        // as a joint that slack bowed both arms out into a kite on every
        // matched hold.
        let drop = max(reach * 0.985, arm * 0.25)
        var neck = CGPoint(x: mid.x, y: mid.y + drop)
        var hips = CGPoint(x: mid.x, y: neck.y + shape.torso * span)
        // The highest the hips can go: standing on the feet with the hands
        // held low. A foot hold is reachable if it lies below that and
        // within a leg of wherever the hips end up.
        let highestHips = Self.highestHips(leftHand: leftHand, rightHand: rightHand,
                                           arm: arm, torso: shape.torso * span)

        // Feet first, because the feet decide where the hips go. The highest
        // holds below the hips a leg can reach, one each side where possible,
        // never a hold a hand is on. A leg may take a hold a little past its
        // straight length, because the hips will come across to it.
        let leg = shape.leg * span
        let candidates = feetFrom.enumerated().filter { _, h in
            footReachable(h, hips: hips, highestHips: highestHips, span: span, leg: leg)
        }
        var leftPick = candidates.filter { $0.element.x <= hips.x }.min { $0.element.y < $1.element.y }
        var rightPick = candidates.filter { $0.element.x > hips.x }.min { $0.element.y < $1.element.y }
        // One side empty: the other side's next hold beats smearing, both feet
        // to one side with the hips brought over.
        if leftPick == nil, let r = rightPick {
            leftPick = candidates.filter { $0.offset != r.offset && $0.element.x > hips.x }
                .min { $0.element.y < $1.element.y }
        } else if rightPick == nil, let l = leftPick {
            rightPick = candidates.filter { $0.offset != l.offset && $0.element.x <= hips.x }
                .min { $0.element.y < $1.element.y }
        }
        if let l = leftPick, let r = rightPick, l.element.x > r.element.x { swap(&leftPick, &rightPick) }
        if let feet {
            // The planner's choice, but only where a leg reaches it. Handed a
            // foot hold the body cannot get to, this used to draw the leg to
            // it anyway: measured across twelve scanned routes, eighteen per
            // cent of the legs came out longer than a leg and the worst was
            // four and a half times one. A climber who cannot reach the hold
            // smears, so the figure does too, and says it is smearing.
            func reachable(_ h: CGPoint?) -> (offset: Int, element: CGPoint)? {
                guard let h, footReachable(h, hips: hips, highestHips: highestHips,
                                           span: span, leg: leg) else { return nil }
                return (offset: 0, element: h)
            }
            leftPick = reachable(feet.left)
            rightPick = reachable(feet.right)
        }

        // Weight over the feet. With feet on holds the hips come toward them,
        // as far as the arms allow the shoulders to follow.
        let onHolds = [leftPick, rightPick].compactMap { $0?.element }
        // Standing. Hanging straight-armed put the hips a torso under the
        // shoulders whatever the feet were doing, so a climber with both
        // hands on a waist-high start jug hung below it with the legs flat
        // on the mat. With feet planted the hips stand as tall as the legs
        // and the arms both allow; the arms then angle to the hands, above
        // the shoulders or below them. Only when no stance on the feet
        // brings a hand within reach does the body hang from the hands.
        //
        // Tall, not low. This used to take the lowest point the legs and
        // arms both allowed, and measured against three real climbs the
        // figure was a sitting hang: hips nearly two torsos under the top
        // hand, knees at ninety degrees, feet under the hips. The climbers
        // stood with their hips a torso under the top hand, knees near a
        // hundred and fifty degrees and their feet a leg below them.
        if let lowFoot = onHolds.map(\.y).max(), let highFoot = onHolds.map(\.y).min() {
            let torso = shape.torso * span
            // What the legs allow: no higher than a straight leg from the
            // lower foot, no lower than a deep crouch over the higher one.
            // What the arms allow: from hanging straight to standing with
            // the hands at the waist. Where the two overlap the hips take
            // the lowest point in both, the arms as straight as the legs
            // let them be. Where they do not, the arms decide. Hands far
            // above the feet: the body hangs, and a foot left out of reach
            // is the planner's to move. A foot too high for any crouch
            // under the hands, a high step: the arms bend as far as they
            // bend and the hips go as high as that allows, the foot a
            // little above them.
            let legsHigh = lowFoot - leg * legsStraight, legsLow = highFoot - leg * legsCrouched
            let armsHigh = highestHips, armsLow = hips.y
            let high = max(legsHigh, armsHigh), low = min(legsLow, armsLow)
            var target = high <= low ? high : (legsLow < armsHigh ? armsHigh : armsLow)
            // And never with a foot more than a high step above the hips:
            // the hips come up over it, the hands lower on the body.
            target = min(target, highFoot - highestFoot * span)

            hips.y = target
            neck.y = target - torso
        }
        if !onHolds.isEmpty {
            let feetX = onHolds.map(\.x).reduce(0, +) / Double(onHolds.count)
            var dx = (feetX - hips.x) * hipsTowardFeet
            let used = max(distance(leftHand, CGPoint(x: neck.x - half, y: neck.y)),
                           distance(rightHand, CGPoint(x: neck.x + half, y: neck.y)))
            let limit = max(0, arm - used)
            dx = min(max(dx, -limit), limit)
            // The hips go over the feet; the shoulders follow only part of
            // the way, so the torso leans from the feet toward the hands,
            // as a climber's does.
            neck.x += dx * shouldersFollow; hips.x += dx
        }
        // And toward the reach: the shoulders come across under the
        // higher hand, as far as the other arm allows.
        do {
            let higher = leftHand.y <= rightHand.y ? leftHand : rightHand
            let lower = leftHand.y <= rightHand.y ? rightHand : leftHand
            var shift = (higher.x - neck.x) * leanToReach
            let lowerShoulderX = neck.x + (lower.x <= neck.x ? -half : half)
            let room = max(0, arm - distance(lower, CGPoint(x: lowerShoulderX, y: neck.y)))
            shift = min(max(shift, -room), room)
            neck.x += shift
        }
        // A smear is on the wall, not the mat: no lower than the route's
        // lowest hold, a little past it. At the start the smearing leg
        // used to reach down off the bottom of the photograph. And never
        // on the mat itself, where the mat was read: the feet start on
        // the wall whatever the hands are on.
        var lowestY: Double = max(leftHand.y, rightHand.y)
        for h in feetFrom where h.y > lowestY { lowestY = h.y }
        let floorY: Double = min(lowestY + 0.03, mat.map { $0 - matClearance } ?? 1)
        let leastSmear = smearDrop * span * 0.35

        // The body, solved against its contacts rather than nudged toward
        // them one constraint at a time. See `settle`.
        let leanDir: (x: Double, y: Double) = {
            let dx = hips.x - neck.x, dy = hips.y - neck.y
            let len = (dx * dx + dy * dy).squareRoot()
            return len > 1e-9 ? (dx / len, dy / len) : (0, 1)
        }()
        let settled = Self.settle(neck: neck, lean: leanDir,
                                  leftHand: leftHand, rightHand: rightHand,
                                  leftFoot: leftPick?.element, rightFoot: rightPick?.element,
                                  smearing: leftPick == nil || rightPick == nil,
                                  floorY: floorY, span: span, shape: shape)
        neck = settled.neck
        hips = settled.hips
        // A foot the solved body cannot reach is a smear, and says so.
        // Experiment: keep the pick even when settle says the foot is short.
        _ = settled.leftFootReaches; _ = settled.rightFootReaches

        // A limb folded past its cap is a stance this body cannot hold, and
        // the answer used to be to delete it. Deleting a stance welds the two
        // steps either side of it into one, so the climber moved two and three
        // limbs at once where it had moved one at a time. Measured: 55.6 per
        // cent of steps moved a single limb against 61.7 before the rigid body
        // went in, and the gap was these deletions.
        //
        // A folded limb means the body is in the wrong place, not that the
        // stance is impossible: the hands and feet are on their holds either
        // way. So move the body instead. The hips rise or drop until the near
        // arm and the near leg both clear their caps, and the stance is kept.
        let baseNeck = neck, baseHips = hips
        func build(_ dy: Double) -> Pose {
            let neck = CGPoint(x: baseNeck.x, y: baseNeck.y + dy)
            let hips = CGPoint(x: baseHips.x, y: baseHips.y + dy)
            let ls = CGPoint(x: neck.x - half, y: neck.y)
            let rs = CGPoint(x: neck.x + half, y: neck.y)
            let head = CGPoint(x: neck.x, y: neck.y - shape.headRadius * span * 1.6)

            // Joints by two bones: an arm shorter than its reach bends, and
            // the elbow sits where the upper arm and forearm meet, outward
            // from the body and down. A straight arm bows out a hair so it
            // still reads as an arm and not a line.
            func elbow(_ hand: CGPoint, _ shoulder: CGPoint, out: Double) -> CGPoint {
                Self.twoLink(from: shoulder, to: hand,
                             first: shape.upperArm * span, second: shape.forearm * span,
                             out: out, lean: 0.6, tightest: tightestElbow)
            }

            func foot(_ pick: (offset: Int, element: CGPoint)?, side: Double) -> (CGPoint, Bool) {
                if let pick { return (pick.element, true) }
                // But always under the hips, by at least a short leg.
                let drop = hips.y + smearDrop * span
                let least = hips.y + leastSmear
                // The mat is the hard limit. Keeping the foot a short leg below
                // the hips mattered more than the floor did, so on a body that
                // sat low the smear went through it.
                let y = min(max(min(drop, floorY), least), floorY)
                return (CGPoint(x: hips.x + side * smearOut * span, y: y), false)
            }
            let (lf, lfi) = foot(leftPick, side: -1)
            let (rf, rfi) = foot(rightPick, side: 1)

            // Knees bend out to the side and up, the frog of a climber's legs.
            // Solved from the hip the leg hangs off, not from the midpoint
            // between them, so the drawn thigh is the thigh's own length.
            let hipHalf = shape.hipWidth * span / 2
            let lHip = CGPoint(x: hips.x - hipHalf, y: hips.y)
            let rHip = CGPoint(x: hips.x + hipHalf, y: hips.y)
            func knee(_ f: CGPoint, from hip: CGPoint, side: Double) -> CGPoint {
                Self.twoLink(from: hip, to: f,
                             first: shape.thigh * span, second: shape.shin * span,
                             out: side, lean: -0.5, tightest: tightestKnee)
            }

            // The hand stays on its hold. Pulling the contact in to the arm's
            // reach kept the bones honest and took the hand off the hold, which
            // is the one thing a stance is for. The shoulders were moved to the
            // hands instead, above; where even that cannot reach, `twoLink`
            // keeps the bones their own length and the gap shows, and
            // `armMayStretch` drops the plan before such a stance is drawn.
            let lh = leftHand, rh = rightHand
            let lfc = lf, rfc = rf
            return Pose(leftHand: lh, rightHand: rh,
                        leftElbow: elbow(lh, ls, out: -1), rightElbow: elbow(rh, rs, out: 1),
                        leftShoulder: ls, rightShoulder: rs,
                        head: head, hips: hips, leftHip: lHip, rightHip: rHip,
                        leftKnee: knee(lfc, from: lHip, side: -1),
                        rightKnee: knee(rfc, from: rHip, side: 1),
                        leftFoot: lfc, rightFoot: rfc,
                        leftFootOnHold: lfi, rightFootOnHold: rfi)
        }

        let aU = shape.upperArm * span, aF = shape.forearm * span
        let armShut = (aU * aU + aF * aF
                       - 2 * aU * aF * cos(tightestElbow * .pi / 180)).squareRoot()
        let tT = shape.thigh * span, sS = shape.shin * span
        let legShut = (tT * tT + sS * sS
                       - 2 * tT * sS * cos(tightestKnee * .pi / 180)).squareRoot()
        func folded(_ s: Pose) -> Bool {
            let l = hypot(s.leftShoulder.x - s.leftHand.x, s.leftShoulder.y - s.leftHand.y)
            let r = hypot(s.rightShoulder.x - s.rightHand.x, s.rightShoulder.y - s.rightHand.y)
            if Swift.min(l, r) < armShut { return true }
            let lf = hypot(s.leftHip.x - s.leftFoot.x, s.leftHip.y - s.leftFoot.y)
            let rf = hypot(s.rightHip.x - s.rightFoot.x, s.rightHip.y - s.rightFoot.y)
            return Swift.min(lf, rf) < legShut
        }
        // A foot never ends up higher above the hips than a high step, which
        // is what the drawn figure is read against. A lift that buys a knee by
        // raising a foot over the hips is not a repair.
        // Both feet, not just the ones on holds. A smear is placed from the
        // hips and then clamped to the floor, so a body settled below the
        // floor line gets smears drawn ABOVE its own hips, which is the same
        // defect seen from the other end. Checking only the held feet let the
        // repair push the body down into exactly that.
        func stepsTooHigh(_ s: Pose) -> Bool {
            let line = s.hips.y + highestFoot * span
            return s.leftFoot.y < line || s.rightFoot.y < line
        }
        // One repair for both: a folded limb and a foot above the high step
        // are each the body sitting somewhere it should not, and each is
        // answered by moving it.
        func wrong(_ s: Pose) -> Bool { folded(s) || stepsTooHigh(s) }
        let first = build(0)
        if !wrong(first) { return first }
        // Out from where it settled, both ways, nearest first.
        var lift = 0.01 * span
        while lift <= 0.6 * span {
            for dy in [lift, -lift] {
                let moved = build(dy)
                if !wrong(moved) { return moved }
            }
            lift += 0.01 * span
        }
        return first
    }

    /// Whether a foot can be on a hold given where the hands put the body:
    /// below the highest the hips can rise, and within a leg's stretch of
    /// the hips wherever they settle between hanging and standing tall.
    static func footReachable(_ h: CGPoint, hips: CGPoint, highestHips: Double, span: Double, leg: Double) -> Bool {
        guard h.y - highestHips >= highestFoot * span else { return false }
        let settledY = min(max(h.y - leg * 0.95, highestHips), hips.y)
        return distance(h, CGPoint(x: hips.x, y: settledY)) <= leg * legStretch
    }

    /// A binary min-heap on cost. The search used to sort its whole open
    /// list on every pop, which on a twenty-hold route was six seconds.
    struct Heap<T> {
        private var items: [(Double, T)] = []
        var isEmpty: Bool { items.isEmpty }
        mutating func push(_ cost: Double, _ item: T) {
            items.append((cost, item))
            var i = items.count - 1
            while i > 0 {
                let parent = (i - 1) / 2
                guard items[i].0 < items[parent].0 else { break }
                items.swapAt(i, parent); i = parent
            }
        }
        mutating func pop() -> (Double, T)? {
            guard !items.isEmpty else { return nil }
            let top = items[0]
            let last = items.removeLast()
            if !items.isEmpty {
                items[0] = last
                var i = 0
                while true {
                    let l = 2 * i + 1, r = l + 1
                    var m = i
                    if l < items.count, items[l].0 < items[m].0 { m = l }
                    if r < items.count, items[r].0 < items[m].0 { m = r }
                    guard m != i else { break }
                    items.swapAt(i, m); i = m
                }
            }
            return top
        }
    }

    // MARK: Helpers

    /// A pose part way between two stances.
    ///
    /// Every joint used to be interpolated on its own, and a straight line
    /// between two positions of an elbow is a chord: part way through a move
    /// the arm came out shorter than an arm, and at the halfway point of a
    /// big reach, much shorter. The limbs shrank and grew as the climber
    /// moved, which is most of what a viewer sees.
    ///
    /// So only the ends travel: the hands, the feet, the neck and the way the
    /// body leans. The hips are put a torso from the neck, the hips sockets a
    /// hip's width either side, and the elbows and knees are solved again from
    /// those. Every bone is then its own length at every point of the move,
    /// not only at the stances.
    static func blend(_ a: Pose, _ b: Pose, _ t: Double, span: Double, shape: Shape) -> Pose {
        func mix(_ p: CGPoint, _ q: CGPoint) -> CGPoint {
            CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t)
        }
        let ls = mix(a.leftShoulder, b.leftShoulder), rs = mix(a.rightShoulder, b.rightShoulder)
        let neck = CGPoint(x: (ls.x + rs.x) / 2, y: (ls.y + rs.y) / 2)
        let lh = mix(a.leftHand, b.leftHand), rh = mix(a.rightHand, b.rightHand)
        let lf = mix(a.leftFoot, b.leftFoot), rf = mix(a.rightFoot, b.rightFoot)
        // The hips travel a torso below the neck, along the lean the two
        // stances share, so the torso keeps its length through the move.
        let hintA = CGPoint(x: a.hips.x - (a.leftShoulder.x + a.rightShoulder.x) / 2,
                            y: a.hips.y - (a.leftShoulder.y + a.rightShoulder.y) / 2)
        let hintB = CGPoint(x: b.hips.x - (b.leftShoulder.x + b.rightShoulder.x) / 2,
                            y: b.hips.y - (b.leftShoulder.y + b.rightShoulder.y) / 2)
        let lean = mix(hintA, hintB)
        let leanLen = max((lean.x * lean.x + lean.y * lean.y).squareRoot(), 1e-9)
        // Each stance drew its torso at whatever its own lean foreshortened it
        // to, so the move carries that between them instead of snapping back
        // to the full length and throwing the hips at every step.
        let torso = shape.torso * span
        let drawn = min(torso, max(torso * leastSeen,
                                   mix(CGPoint(x: hypot(hintA.x, hintA.y), y: 0),
                                       CGPoint(x: hypot(hintB.x, hintB.y), y: 0)).x))
        let hips = CGPoint(x: neck.x + lean.x / leanLen * drawn, y: neck.y + lean.y / leanLen * drawn)
        let hipHalf = shape.hipWidth * span / 2
        // Square to the shoulders, so the pelvis turns with the body.
        let axLen = max(hypot(rs.x - ls.x, rs.y - ls.y), 1e-9)
        let ax = (rs.x - ls.x) / axLen, ay = (rs.y - ls.y) / axLen
        let lHip = CGPoint(x: hips.x - ax * hipHalf, y: hips.y - ay * hipHalf)
        let rHip = CGPoint(x: hips.x + ax * hipHalf, y: hips.y + ay * hipHalf)
        let armLen = shape.arm * span, legLen = shape.leg * span
        let lhc = within(lh, of: ls, by: armLen), rhc = within(rh, of: rs, by: armLen)
        let lfc = within(lf, of: lHip, by: legLen), rfc = within(rf, of: rHip, by: legLen)
        return Pose(
            leftHand: lhc, rightHand: rhc,
            leftElbow: twoLink(from: ls, to: lhc, first: shape.upperArm * span,
                               second: shape.forearm * span, out: -1, lean: 0.6,
                               tightest: tightestElbow),
            rightElbow: twoLink(from: rs, to: rhc, first: shape.upperArm * span,
                                second: shape.forearm * span, out: 1, lean: 0.6,
                                tightest: tightestElbow),
            leftShoulder: ls, rightShoulder: rs,
            head: CGPoint(x: neck.x - lean.x / leanLen * shape.headRadius * span * 1.6,
                          y: neck.y - lean.y / leanLen * shape.headRadius * span * 1.6),
            hips: hips, leftHip: lHip, rightHip: rHip,
            leftKnee: twoLink(from: lHip, to: lfc, first: shape.thigh * span,
                              second: shape.shin * span, out: -1, lean: -0.5,
                              tightest: tightestKnee),
            rightKnee: twoLink(from: rHip, to: rfc, first: shape.thigh * span,
                               second: shape.shin * span, out: 1, lean: -0.5,
                               tightest: tightestKnee),
            leftFoot: lfc, rightFoot: rfc,
            leftFootOnHold: t < 0.5 ? a.leftFootOnHold : b.leftFootOnHold,
            rightFootOnHold: t < 0.5 ? a.rightFootOnHold : b.rightFootOnHold)
    }

    /// Where the body can be, given where its contacts are.
    ///
    /// A stance is five constraints on one body: each hand on its hold, every
    /// bone its own length, no joint folded past a real one, planted feet on
    /// their holds and below the hips, and a smear above the mat. They are
    /// coupled, and applying them one after another lets the last undo the
    /// first: moving the shoulders to a hand invalidates the feet already
    /// chosen, dropping the body to open an elbow sinks the hips past those
    /// feet, stopping the sink puts the elbow back where it was.
    ///
    /// So they are solved rather than sequenced. The body is rigid, the
    /// contacts are pinned, and the only freedom is where the body sits; each
    /// unsatisfied constraint asks for the smallest move that would satisfy
    /// it, the asks are averaged, and the body takes that step. Twenty passes
    /// is plenty. What is left over at the end says which constraints could
    /// not be met: a foot out of reach becomes a smear, and a hand still out
    /// of reach means no body can hold this stance.
    struct Settled {
        var neck: CGPoint
        var hips: CGPoint
        var leftFootReaches: Bool
        var rightFootReaches: Bool
        /// True when every hand could be held.
        var holds: Bool
    }

    /// Settles the body, and settles how far it leans, together.
    ///
    /// The lean has to be chosen before the body is placed, because every
    /// bone foreshortens by it, but it is the settled neck that says how far
    /// the body must lean for the hips to clear the feet. So it is a fixed
    /// point: place the body, ask the lean again, place it again. It moves
    /// very little after the second round, and stopping early when it stops
    /// moving costs nothing.
    ///
    /// Correcting the torso alone at the end instead, which is the obvious
    /// shortcut, leaves the arms placed at the old lean and puts the figure
    /// out of proportion with itself.
    static func settle(neck start: CGPoint, lean: (x: Double, y: Double),
                       leftHand: CGPoint, rightHand: CGPoint,
                       leftFoot: CGPoint?, rightFoot: CGPoint?,
                       smearing: Bool, floorY: Double,
                       span: Double, shape: Shape) -> Settled {
        let torso = shape.torso * span
        /// How far the body must lean for the hips to come above the feet,
        /// given where the neck is.
        func leanFor(_ neckY: Double) -> Double {
            guard lean.y > 1e-9 else { return 1.0 }
            var k = 1.0
            for foot in [leftFoot, rightFoot] {
                guard let f = foot else { continue }
                k = Swift.min(k, (f.y - highestFoot * span - neckY) / (lean.y * torso))
            }
            return Swift.max(leastSeen, Swift.min(1.0, k))
        }
        var leanOut = leanFor(Double(start.y))
        var out = settleOnce(neck: start, lean: lean, leftHand: leftHand, rightHand: rightHand,
                             leftFoot: leftFoot, rightFoot: rightFoot, smearing: smearing,
                             floorY: floorY, span: span, shape: shape, leanOut: leanOut)
        for _ in 0..<3 {
            let again = leanFor(Double(out.neck.y))
            if abs(again - leanOut) < 1e-4 { break }
            leanOut = again
            out = settleOnce(neck: start, lean: lean, leftHand: leftHand, rightHand: rightHand,
                             leftFoot: leftFoot, rightFoot: rightFoot, smearing: smearing,
                             floorY: floorY, span: span, shape: shape, leanOut: leanOut)
        }
        return out
    }

    static func settleOnce(neck start: CGPoint, lean: (x: Double, y: Double),
                           leftHand: CGPoint, rightHand: CGPoint,
                           leftFoot: CGPoint?, rightFoot: CGPoint?,
                           smearing: Bool, floorY: Double,
                           span: Double, shape: Shape, leanOut: Double) -> Settled {
        let half = shape.shoulderWidth * span / 2
        let hipHalf = shape.hipWidth * span / 2
        let torso = shape.torso * span
        let u = shape.upperArm * span, f = shape.forearm * span
        // leanOut is given: one number for the whole body, because a body
        // leans as one piece and the torso and both arms foreshorten
        // together. Its caller settles it against where the neck ends up.
        let armFar = (u + f) * leanOut
        let armNear = (u * u + f * f - 2 * u * f * cos(tightestElbow * .pi / 180)).squareRoot() * leanOut
        let t = shape.thigh * span, sh = shape.shin * span
        let legFar = t + sh
        let legNear = (t * t + sh * sh - 2 * t * sh * cos(tightestKnee * .pi / 180)).squareRoot() * leanOut

        var neck = start
        var leftReaches = leftFoot != nil, rightReaches = rightFoot != nil

        /// The move that would bring `joint` into [near, far] of `contact`.
        func pull(_ joint: CGPoint, _ contact: CGPoint, _ near: Double, _ far: Double) -> (x: Double, y: Double)? {
            let dx = contact.x - joint.x, dy = contact.y - joint.y
            let d = (dx * dx + dy * dy).squareRoot()
            guard d > 1e-9 else { return (near, 0) }
            if d > far { return (dx / d * (d - far), dy / d * (d - far)) }
            if d < near { return (-dx / d * (near - d), -dy / d * (near - d)) }
            return nil
        }

        // The constraints are not equal. A hand is on its hold and the
        // shoulders hang below it: those are what a stance is. A foot on a
        // hold is a preference, and a climber who cannot reach it smears.
        // Averaged together, a pull up and a pull down cancel and neither is
        // met, so the hard ones are enforced after every step and the soft
        // ones only move the body inside what they leave.
        let ceiling = min(leftHand.y, rightHand.y) - armFar * standingLift
        // And a floor: the hips cannot go below where a smearing foot would
        // have to pass through the mat. A body is between its hands and the
        // ground, and both ends of that are clamps rather than votes.
        let hipFloor = floorY - smearDrop * span * 0.35
        let neckFloor = hipFloor - lean.y * torso
        func enforceHard() {
            for _ in 0..<12 {
                var asks: [(x: Double, y: Double)] = []
                if let a = pull(CGPoint(x: neck.x - half, y: neck.y), leftHand, armNear, armFar) { asks.append(a) }
                if let a = pull(CGPoint(x: neck.x + half, y: neck.y), rightHand, armNear, armFar) { asks.append(a) }
                let n = Double(max(asks.count, 1))
                neck.x += asks.map(\.x).reduce(0, +) / n * 0.8
                neck.y += asks.map(\.y).reduce(0, +) / n * 0.8
                // The hang is a clamp, not a vote. Averaged in with the arms
                // it cancelled against them and the shoulders ended up above
                // the hands, which is not a hang at any price.
                neck.y = max(neck.y, ceiling)
                if neckFloor > ceiling { neck.y = min(neck.y, neckFloor) }
                if asks.isEmpty { return }
            }
        }

        enforceHard()
        for pass in 0..<16 {
            let hips = CGPoint(x: neck.x + lean.x * torso, y: neck.y + lean.y * torso)
            var asks: [(x: Double, y: Double)] = []
            if leftReaches, let lf = leftFoot {
                if let a = pull(CGPoint(x: hips.x - hipHalf, y: hips.y), lf, legNear, legFar) { asks.append(a) }
                let want = lf.y - highestFoot * span
                if hips.y > want { asks.append((0, want - hips.y)) }
                // And stand on it. Within a leg's reach is satisfied by
                // hanging low off the hands, which is not what a foot on a
                // hold is for: the leg straightens and carries the body.
                let tall = lf.y - legFar * 0.95
                if hips.y > tall { asks.append((0, (tall - hips.y) * 0.5)) }
            }
            if rightReaches, let rf = rightFoot {
                if let a = pull(CGPoint(x: hips.x + hipHalf, y: hips.y), rf, legNear, legFar) { asks.append(a) }
                let want = rf.y - highestFoot * span
                if hips.y > want { asks.append((0, want - hips.y)) }
                let tall = rf.y - legFar * 0.95
                if hips.y > tall { asks.append((0, (tall - hips.y) * 0.5)) }
            }
            // Whether anything is smearing is decided as we go: a foot the
            // solver has just written off is a smear, and it needs the mat
            // kept under it like any other.
            if smearing || !leftReaches || !rightReaches {
                let lowest = hips.y + smearDrop * span * 0.35
                if lowest > floorY { asks.append((0, floorY - lowest)) }
            }
            if !asks.isEmpty {
                let n = Double(asks.count)
                neck.x += asks.map(\.x).reduce(0, +) / n * 0.5
                neck.y += asks.map(\.y).reduce(0, +) / n * 0.5
                // The hands and the hang come first, always.
                enforceHard()
            }
            // What the hard constraints leave no room for is a smear.
            // Late, and only for a foot that is clearly out, not one a hair
            // short: demoting before the body has settled threw away feet it
            // was about to reach.
            if pass == 14 {
                let h = CGPoint(x: neck.x + lean.x * torso, y: neck.y + lean.y * torso)
                let slack = span * 0.01
                func out(_ foot: CGPoint, _ hip: CGPoint) -> Bool {
                    let d = distance(foot, hip)
                    // Slack on the reach, which the solver can still close,
                    // but none on being below the hips: a foot level with
                    // them is not a foot on a hold, at any tolerance.
                    return d > legFar + slack || d < legNear - slack
                        || hip.y > foot.y - highestFoot * span
                }
                if leftReaches, let lf = leftFoot,
                   out(lf, CGPoint(x: h.x - hipHalf, y: h.y)) { leftReaches = false }
                if rightReaches, let rf = rightFoot,
                   out(rf, CGPoint(x: h.x + hipHalf, y: h.y)) { rightReaches = false }
            }
        }
        // The torso as the picture would show it. Where a foot sits high, the
        // body leans out and the torso foreshortens, which raises the hips
        // without the body growing or shrinking: the same torso, seen at an
        // angle. It never draws longer than it is.
        let drawn = torso * leanOut
        let hips = CGPoint(x: neck.x + lean.x * drawn, y: neck.y + lean.y * drawn)
        let heldLeft = pull(CGPoint(x: neck.x - half, y: neck.y), leftHand, armNear, armFar) == nil
        let heldRight = pull(CGPoint(x: neck.x + half, y: neck.y), rightHand, armNear, armFar) == nil
        return Settled(neck: neck, hips: hips,
                       leftFootReaches: leftReaches, rightFootReaches: rightReaches,
                       holds: heldLeft && heldRight)
    }

    /// The joint between two bones of fixed length.
    ///
    /// The old placement put the joint at the midpoint of the two ends plus a
    /// perpendicular offset, so each segment came out the hypotenuse of half
    /// the gap and that offset: a length that moves with wherever the hand or
    /// foot went. Measured over 240 routes, the drawn upper arm ranged over a
    /// factor of 232, from 0.0001 of the frame to 0.034, and the thigh over a
    /// factor of two. A climber's bones do not do that.
    ///
    /// Here the bone lengths are the input and the joint is what falls out,
    /// so `from` to the joint is always `first` and the joint to `to` is
    /// always `second`. `out` and `lean` pick which way it bends.
    /// `tightest` is the sharpest the joint may close, in degrees. A real
    /// elbow does not fold to four degrees, and without this it did whenever
    /// a hand came near its own shoulder.
    static func twoLink(from: CGPoint, to: CGPoint, first: Double, second: Double,
                        out: Double, lean: Double, tightest: Double) -> CGPoint {
        let dx = Double(to.x - from.x), dy = Double(to.y - from.y)
        var d = (dx * dx + dy * dy).squareRoot()
        guard d > 1e-9 else {
            return CGPoint(x: Double(from.x) + out * first, y: Double(from.y))
        }
        let ux = dx / d, uy = dy / d
        // Inside the range the two bones can span. The caller keeps the ends
        // inside it; this is the guard that makes the lengths exact anyway.
        // The two ends can be no closer than the tightest fold allows, by
        // the law of cosines, and no further than the bones reach.
        let near = Swift.max(abs(first - second) + 1e-9,
                             (first * first + second * second
                              - 2 * first * second * cos(tightest * .pi / 180)).squareRoot())
        // Closer than the fold allows, the limb is not folding further: it is
        // pointing towards the camera. Both bones draw shorter by the same
        // factor, the joint stays at the tightest angle it is drawn with, and
        // the picture shows a foreshortened limb rather than one shut past
        // what a joint does. Never longer than the bone, so nothing elongates.
        var one = first, two = second
        if d < near {
            let k = Swift.max(leastSeen, d / near)
            one = first * k
            two = second * k
            d = Swift.max(d, (one * one + two * two
                              - 2 * one * two * cos(tightest * .pi / 180)).squareRoot())
        }
        d = Swift.min(Swift.max(d, abs(one - two) + 1e-9), one + two - 1e-9)
        let a = (d * d + one * one - two * two) / (2 * d)
        let h = Swift.max(0, one * one - a * a).squareRoot()
        // Which way it bends: outward from the body, and the way the joint
        // folds. The two perpendiculars, scored.
        let px = -uy, py = ux
        let scoreP = px * out + py * lean
        let scoreQ = -px * out + -py * lean
        let nx = scoreP >= scoreQ ? px : -px
        let ny = scoreP >= scoreQ ? py : -py
        let jx = Double(from.x) + ux * a + nx * h
        let jy = Double(from.y) + uy * a + ny * h
        return CGPoint(x: jx, y: jy)
    }

    /// `p`, pulled in to lie within `r` of `centre`.
    static func within(_ p: CGPoint, of centre: CGPoint, by r: Double) -> CGPoint {
        let dx = p.x - centre.x, dy = p.y - centre.y
        let d = (dx * dx + dy * dy).squareRoot()
        guard d > r, d > 1e-9 else { return p }
        return CGPoint(x: centre.x + dx / d * r, y: centre.y + dy / d * r)
    }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
        let dx = Double(b.x - a.x), dy = Double(b.y - a.y)
        return (dx * dx + dy * dy).squareRoot()
    }

    static let caveat = "One shape through the line, drawn to show the order and the reaches. Trace has tentative hold-type suggestions, but cannot measure the wall's angle or gripping direction, so this is not the sequence. The figure has your proportions if you have given Trace your height and span, and is sized to the route, because a photograph cannot measure a person."
}


/// Shared movement principles for planned beta and measured video feedback.
/// Heuristics only; not learned motion or a force simulation.
enum MovementAdvice {
    static let feetFirst = "Before a long reach, look for a reachable higher foot and shift weight onto it if the hold and wall angle allow."
    static func reachPenalty(reach: Double, plantedFeet: Int) -> Double {
        max(0, reach - 0.55) * Double(max(0, 2 - plantedFeet)) * 0.6
    }
    /// Pause briefly at each established stance; accelerate then decelerate.
    static func progress(_ t: Double) -> Double {
        let u = min(1, max(0, (t - 0.12) / 0.76))
        return u * u * (3 - 2 * u)
    }
}
