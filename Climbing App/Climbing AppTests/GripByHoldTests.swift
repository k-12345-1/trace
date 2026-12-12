import Testing
import Foundation
@testable import ClimbingApp

/// The hold types reach the planner on the right holds.
///
/// This is the last link of the chain the app is for: the scanner finds the
/// holds, the shapes guess what each one is, the climber corrects the guess,
/// and that answer is what the plan is made from. Nothing tested it, and the
/// code it came from records a bug it already had, hanging every type on the
/// wrong hold because the array was in the route's order and the line
/// reorders the holds.
private func hold(_ x: Double, _ y: Double) -> CGRect {
    CGRect(x: x, y: y, width: 0.04, height: 0.04)
}

@Suite("Grip by hold")
struct GripByHoldTests {

    @Test func theClimbersAnswerBeatsTheGuess() {
        let holds = [hold(0.1, 0.9), hold(0.2, 0.8)]
        let grip = BetaEngine.gripByHold(holds: holds,
                                         answered: [.jugs, nil],
                                         guessed: [.crimps, .crimps])
        #expect(grip[holds[0]] == ClimbNotes.HoldType.jugs.grip)
        #expect(grip[holds[1]] == ClimbNotes.HoldType.crimps.grip)
        #expect(ClimbNotes.HoldType.jugs.grip != ClimbNotes.HoldType.crimps.grip,
                "the test says nothing if a jug and a crimp hold the same")
    }

    @Test func aHoldWithNoOpinionIsLeftOut() {
        let holds = [hold(0.1, 0.9), hold(0.2, 0.8)]
        let grip = BetaEngine.gripByHold(holds: holds, answered: [nil, nil], guessed: [nil, .jugs])
        #expect(grip[holds[0]] == nil)
        #expect(grip.count == 1)
    }

    @Test func shortAnswersAndGuessesDoNotCrash() {
        let holds = [hold(0.1, 0.9), hold(0.2, 0.8), hold(0.3, 0.7)]
        let grip = BetaEngine.gripByHold(holds: holds, answered: [.jugs], guessed: [])
        #expect(grip.count == 1)
        #expect(grip[holds[0]] == ClimbNotes.HoldType.jugs.grip)
    }

    /// The bug the comment records: the grip must follow the hold, not its
    /// place in the list, because the line puts the holds in its own order.
    @Test func theGripFollowsTheHoldWhenTheOrderChanges() {
        let a = hold(0.1, 0.9), b = hold(0.5, 0.5), c = hold(0.9, 0.1)
        let grip = BetaEngine.gripByHold(holds: [a, b, c],
                                         answered: [.jugs, .crimps, .slopers], guessed: [])
        // However the line reorders them, each hold keeps its own type.
        for (h, k) in [(c, ClimbNotes.HoldType.slopers), (a, .jugs), (b, .crimps)] {
            #expect(grip[h] == k.grip, "the grip moved off its hold")
        }
    }
}
