import Testing
import SwiftUI
@testable import ClimbingApp

/// The plates are drawn from generated strings, so the thing that can quietly
/// break is the parser: a mark that fails to read leaves an empty path, and an
/// empty path draws nothing at all rather than drawing wrongly. A blank plate
/// on a phone looks like a layout bug and would be chased for an hour.
struct GripPlateTests {

    @Test func readsTheCommandsThePlatesUse() {
        #expect(GripPlate.path("M10 20 L30 40 Z").boundingRect == CGRect(x: 10, y: 20, width: 20, height: 20))
        #expect(GripPlate.path("M0 0 H10 V5 Z").boundingRect == CGRect(x: 0, y: 0, width: 10, height: 5))
        // Repeated pairs after a move are lines, as in SVG.
        #expect(GripPlate.path("M0 0 10 0 10 10").boundingRect == CGRect(x: 0, y: 0, width: 10, height: 10))
        // A curve stays inside the hull of its own points.
        let q = GripPlate.path("M0 0 Q10 0 10 10").boundingRect
        #expect(q.minX >= 0 && q.maxX <= 10 && q.minY >= 0 && q.maxY <= 10)
        // Several subpaths in one string, which is how the wall hatching is written.
        #expect(GripPlate.path("M0 0 L5 5 M20 20 L30 30").boundingRect
                == CGRect(x: 0, y: 0, width: 30, height: 30))
    }

    @Test func nothingMalformedSpins() {
        #expect(GripPlate.path("").isEmpty)
        #expect(GripPlate.path("M").isEmpty)
        #expect(GripPlate.path("L 4 5").boundingRect.width == 0)
    }

    @Test func everyHoldDrawsSomethingInsideItsBox() {
        // A little room past the edge: the arm on the jug runs off the plate
        // on purpose, the way a drawing of an arm has to.
        let box = CGRect(x: -3, y: -3, width: 106, height: 106)
        for hold in ClimbNotes.HoldType.allCases {
            let marks = GripPlate.marks(for: hold)
            #expect(marks.count >= 4, "\(hold.label) has only \(marks.count) marks")
            for mark in marks {
                let p = GripPlate.path(mark.d)
                #expect(!p.isEmpty, "\(hold.label) failed to read: \(mark.d.prefix(40))")
                #expect(box.contains(p.boundingRect),
                        "\(hold.label) draws outside the plate: \(p.boundingRect)")
                #expect(mark.fill != nil || mark.stroke != nil,
                        "\(hold.label) has a mark that is neither filled nor stroked")
            }
            // Every plate marks exactly the one thing its tip is about.
            #expect(marks.contains { $0.fill == .accent || $0.stroke == .accent },
                    "\(hold.label) has nothing in the accent")
            #expect(!GripPlate.caption(for: hold).isEmpty)
        }
    }

    @Test func theCautionIsSaidBeforeAnyOfIt() {
        #expect(GripPlate.caution.count == 3)
        #expect(GripPlate.caution.contains { $0.lowercased().contains("not measured") })
    }
}
