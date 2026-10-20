import Testing
import Foundation
@testable import ClimbingApp

/// What the holds asked of the hands.
///
/// The one part of Trace that is not measured, so the tests are about it
/// staying keyed to what the climber said and staying complete.
@Suite("Grip guidance")
struct GripTests {

    @Test func everyHoldTypeHasSomethingToSay() {
        for hold in ClimbNotes.HoldType.allCases {
            let note = GripEngine.note(for: hold)
            #expect(note.hold == hold)
            #expect(!note.grip.isEmpty)
            #expect(note.body.count > 120, "\(hold) says too little")
        }
    }

    /// A climb nobody tagged gets nothing, rather than a wall of general
    /// advice about holds that may not have been on it.
    @Test func anUntaggedClimbGetsNothing() {
        #expect(GripEngine.notes(for: []).isEmpty)
    }

    @Test func onlyTheTaggedHoldsAreShown() {
        let notes = GripEngine.notes(for: [.crimps, .slopers])
        #expect(notes.count == 2)
        #expect(notes.map(\.hold).contains(.crimps))
        #expect(notes.map(\.hold).contains(.slopers))
        #expect(!notes.map(\.hold).contains(.jugs))
    }

    /// The order does not follow the order a set happens to iterate in, so
    /// the same climb reads the same way twice.
    @Test func theOrderIsStable() {
        let first = GripEngine.notes(for: [.volumes, .crimps, .pockets]).map(\.hold)
        for _ in 0..<20 {
            #expect(GripEngine.notes(for: [.volumes, .crimps, .pockets]).map(\.hold) == first)
        }
        // Declaration order, which is what the tag picker shows.
        #expect(first == ClimbNotes.HoldType.allCases.filter { first.contains($0) })
    }

    /// It says what it is. The screen leans on this line to keep grip from
    /// being read as one of the measurements above it.
    @Test func itSaysItIsNotAMeasurement() {
        #expect(GripEngine.caveat.lowercased().contains("not a reading"))
    }
}
