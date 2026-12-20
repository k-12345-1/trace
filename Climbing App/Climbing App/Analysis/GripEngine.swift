import Foundation

/// What the holds on a climb ask of the hand.
///
/// This is the one part of Trace that is not measured. Everything else is read
/// off the footage; grip is not.
///
/// That used to be justified by the shape of the API: body pose gives a wrist
/// and no fingers, so the fingers were said to be unseeable. Vision also ships
/// a hand pose request with twenty-one landmarks, and the claim was never put
/// to it, so it has been. On a whole frame it finds nothing at all, which is
/// no surprise when the hand is a hundredth of a 4K picture. Cropped to where
/// body pose says the wrist is and blown up, it does far better: on katie0676
/// it found a hand in seventy-six percent of the wrists it was given, and on
/// katie0674 in thirty-eight.
///
/// Finding a hand is not reading a grip. The joint that separates a half crimp
/// from a full one is the last knuckle, and its confidence came out at a
/// median of 0.53 on the better clip and 0.32 on the worse one, with barely
/// half the readings above a half on the first and a quarter on the second.
/// That is before the obvious problem: on a hold the fingers are wrapped over
/// the hold and behind it, which is exactly the moment the grip matters and
/// exactly the moment they cannot be seen.
///
/// Then the question that matters was asked rather than argued: would a
/// reading that only spoke when it had the evidence ever have the evidence?
///
/// A grip is told from another grip at the last knuckle of each finger and
/// the fingertip past it. Counting the wrist samples where every one of those
/// joints clears half confidence, across five clips sampled twice a second:
/// 45 percent on katie0673, 29 on climb0514, and then 5, 4 and 3 on the rest.
/// On a boulder of twenty seconds, three percent is one usable frame. A
/// climber's grip cannot be characterised from one frame, and a feature that
/// says nothing on three climbs in five and speaks from a handful of frames
/// on the others is not a measurement of how somebody gripped: it is an
/// occasional guess wearing a confidence gate.
///
/// The reason is not the detector. It is that a hand on a hold has its
/// fingers wrapped over the hold and behind it, which is the moment the grip
/// matters and the moment it cannot be seen. A better model does not move
/// that.
///
/// That sentence was reasoned from confidence numbers and never checked by
/// eye, which is how a claim about what a picture contains gets settled
/// without looking at the picture. So the pictures were cut out and looked
/// at: a box about one torso across around each wrist, which on these clips
/// is a hand and the hold it is on, at eleven moments across katie0673 and
/// climb0514. `HANDLOOK=clip:t1,t2 ./judge` renders them.
///
/// It holds. In every crop where the hand is on a hold, the fingers go over
/// the lip and the fingertips and last knuckles are on the far side of it.
/// The thumb-over-index that defines a full crimp is behind the hold in all
/// of them. On climb0514 the crops are clear enough to count knuckles and
/// still do not show the joint the advice turns on.
///
/// One thing the looking adds rather than confirms. An open hand is often
/// legible: on a sloper with the palm laid flat there is nothing hidden and
/// it reads as an open hand at a glance. So the footage does carry
/// open-against-closed some of the time, even though it does not carry half
/// crimp against full crimp.
///
/// The caveat used to say Trace cannot tell one grip from another, which is
/// broader than what the pictures show, and it was left alone on the grounds
/// that narrowing it would be proposing a feature rather than correcting an
/// error. That is the wrong way round. Saying precisely which grips cannot be
/// told apart proposes nothing, and a blindness claimed wider than the
/// measured one is as inaccurate as a sight claimed wider than it: the
/// sentence a climber reads should be the one the numbers above support, and
/// those numbers are about the last knuckle, which is half crimp against
/// full crimp. What the looking found legible, an open hand on a sloper,
/// stays unclaimed, because nothing here attempts it.
///
/// So the honest statement is narrower than the old one and the design stays
/// as it is. Trace does not read your fingers, and could not read them often
/// enough to name your grip on the hold you were actually pulling on. It is
/// not that no camera could ever see them, and if Apple's hand pose improves
/// the numbers above are the ones to re-measure.
///
/// So it is keyed to the hold types the climber tagged on the climb, and it is
/// shown as what those holds ask for rather than as what their hands did. That
/// is honest, and it is also the moment it is useful: a climber looking back at
/// a problem they just failed on, deciding what to do differently next burn.
///
/// The content is ordinary coaching consensus, not a finding, and the screen
/// says so.
enum GripEngine {

    struct Note: Identifiable {
        var id: String { hold.rawValue }
        let hold: ClimbNotes.HoldType
        /// The grip these holds call for, named the way a coach names it.
        let grip: String
        /// What that does to the hand, and why it matters.
        let body: String
    }

    static func notes(for holds: Set<ClimbNotes.HoldType>) -> [Note] {
        // In the order they are declared, so a climb tagged with three types
        // reads the same way every time.
        ClimbNotes.HoldType.allCases.filter { holds.contains($0) }.map { note(for: $0) }
    }

    static func note(for hold: ClimbNotes.HoldType) -> Note {
        switch hold {
        case .crimps:
            return Note(
                hold: hold,
                grip: "Half crimp, and full crimp only when the edge gives you nothing else",
                body: "A full crimp wraps the thumb over the index finger and bends the last knuckle backwards. It is the strongest shape on a small edge and the hardest on the hand: it concentrates the load on the A2 pulley, the band that holds the tendon against the bone at the base of the finger, which is the most commonly injured structure in climbing. A half crimp keeps that last knuckle flat and spreads the same load further down the finger. Train the half crimp, climb on it by default, and keep the full crimp for the edge that refuses everything else."
            )
        case .slopers:
            return Note(
                hold: hold,
                grip: "Open hand, as much skin on the hold as you can get",
                body: "There is no edge to pull on, so nothing is holding you but friction, and friction is the area of skin times how hard it is pressed. Open the hand right out and lay the whole palm and all four fingers on. Then look at your elbow: a sloper takes load when the arm hangs under it and lets go when you pull out and away from the wall, so drop the elbow, drop the wrist, and get your hips in so your weight presses into the hold instead of levering off it."
            )
        case .pinches:
            return Note(
                hold: hold,
                grip: "Thumb opposing the fingers, forearm in line with the hold",
                body: "A pinch is the one grip where the thumb does real work, squeezing against the fingers rather than hanging off them. Most of the strength is in how square the hand is to the hold: turn the forearm so the line of the pinch runs along it, and the thumb and fingers pull straight at each other. Turn it off-axis and the thumb is fighting your own wrist. It tires quickly, so it rewards moving through rather than sitting on it."
            )
        case .pockets:
            return Note(
                hold: hold,
                grip: "Middle and ring together where it takes two, never full crimped",
                body: "A pocket puts your whole weight through one or two tendons instead of four, which is why it is the grip most worth warming up for and the one least worth trying tired. Where the pocket takes two fingers, middle and ring are the pairing to use: they are closest in length and strength, so the load splits evenly. Index and middle feels more natural and loads the two least-matched tendons in the hand. Keep the fingers open rather than crimped, and step up to a pocket rather than snatching it."
            )
        case .jugs:
            return Note(
                hold: hold,
                grip: "Whatever is comfortable, and get your weight off your hands",
                body: "A jug costs nothing to hold, which means on a jug the grip is not what is tiring you: hanging is. This is where arms go straight, shoulders stay engaged rather than sagging, and a hand comes off to shake out. The common mistake on an easy hold is to keep squeezing it, and the forearm pays for that on the hard move two later."
            )
        case .footChips:
            return Note(hold: hold, grip: "Primarily for feet", body: "Look at the usable edge until your shoe settles on it. Some small holds can also take fingers. If this one does, change its label so Trace can include it in the hand sequence.")
        case .volumes:
            return Note(
                hold: hold,
                grip: "Palms, and body position doing the work instead of the hand",
                body: "A volume often gives the hand nothing to hold at all. What keeps you on it is where your weight is: hips close, feet smeared high and trusted, and the push coming from the legs. Treat a hand on a volume as a point of contact to balance against rather than something to pull on, and the move stops being a strength problem."
            )
        }
    }

    /// What this section is and is not, said on the screen rather than left to
    /// the reader to assume.
    static let caveat = "General guidance for the holds you tagged, not a reading of your hands. Trace can often find your hand in the frame, but not reliably enough to tell a half crimp from a full one on the hold you were actually pulling on."
}
