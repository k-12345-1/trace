import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// The way back down the wall.
///
/// A down climb is the set of holds a gym leaves up so people can get off the
/// wall instead of dropping off it. It is usually its own colour and shared by
/// every problem on that stretch, so it is not part of any one route, and a
/// sequence planned through it climbs something nobody set.
@Suite("The down climb")
struct DownClimbTests {
    private func hold(_ x: Double, _ y: Double, _ s: Double = 0.05) -> CGRect {
        CGRect(x: x - s / 2, y: y - s / 2, width: s, height: s)
    }

    private func route(holds: [CGRect]) -> Route {
        Route(gymID: UUID(), name: "Test", grade: "V2", colorHex: "#3366CC",
              photoFilename: "none.jpg", holds: holds)
    }

    /// Marking a hold moves the stickers with it.
    ///
    /// This is the whole risk in the feature. Dropping a hold shifts every
    /// index after it, so a start sticker left where it was points at whatever
    /// slid into the gap, and the planner begins the route a move in without
    /// anything looking wrong.
    @Test func theStickersFollowTheHoldsThatRemain() {
        let holds = (0..<6).map { hold(0.5, 0.9 - Double($0) * 0.12) }
        var r = route(holds: holds)
        r.startHolds = [4, 5]      // the two lowest
        r.finishHolds = [0]        // the highest
        r.setDown(true, at: 1)        // a down-climb hold in the middle

        let out = r.withoutTheDownClimb()
        #expect(out.holds.count == 5)
        #expect(!out.holds.contains(holds[1]))
        // 4 and 5 each lost one hold below them in the list, so they shift
        // down by one; 0 is before the gap and does not move.
        #expect(out.starts == [3, 4])
        #expect(out.finishes == [0])
        // And they still name the same holds they named before.
        #expect(out.starts.map { out.holds[$0] } == [holds[4], holds[5]])
        #expect(out.finishes.map { out.holds[$0] } == [holds[0]])
    }

    /// A route with no down climb is handed over untouched.
    @Test func nothingMarkedChangesNothing() {
        let holds = (0..<4).map { hold(0.5, 0.9 - Double($0) * 0.2) }
        var r = route(holds: holds)
        r.startHolds = [3]
        r.finishHolds = [0]
        let out = r.withoutTheDownClimb()
        #expect(out.holds == holds)
        #expect(out.starts == [3])
        #expect(out.finishes == [0])
    }

    /// Outlines are dropped alongside their holds, not left behind.
    ///
    /// They are matched to holds by position, so an outline list that keeps
    /// the dropped hold's entry hangs every outline after it on the wrong
    /// hold.
    @Test func outlinesStayWithTheirHolds() {
        let holds = (0..<4).map { hold(0.5, 0.9 - Double($0) * 0.2) }
        var r = route(holds: holds)
        r.outlines = holds.indices.map { i in
            [CGPoint(x: Double(i), y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1)]
        }
        r.setDown(true, at: 2)
        let out = r.withoutTheDownClimb()
        #expect(out.outlines.count == 3)
        // The marker baked into each outline says which hold it came from.
        #expect(out.outlines.map { $0[0].x } == [0, 1, 3])
    }

    /// Marking and unmarking is symmetrical.
    @Test func itCanBeTakenBack() {
        let holds = (0..<3).map { hold(0.5, 0.9 - Double($0) * 0.2) }
        var r = route(holds: holds)
        r.setDown(true, at: 1)
        #expect(r.isDown(at: 1))
        #expect(r.withoutTheDownClimb().holds.count == 2)
        r.setDown(false, at: 1)
        #expect(!r.isDown(at: 1))
        #expect(r.withoutTheDownClimb().holds.count == 3)
    }

    /// A down climb never reaches the planner.
    @Test func theLineDoesNotClimbIt() throws {
        var holds: [CGRect] = []
        for i in 0..<6 { holds.append(hold(i % 2 == 0 ? 0.42 : 0.58, 0.85 - Double(i) * 0.12)) }
        holds.append(hold(0.90, 0.80))   // a down-climb jug off to one side
        holds.append(hold(0.90, 0.55))
        var r = route(holds: holds)
        r.startHolds = [0, 1]
        r.finishHolds = [5]
        r.setDown(true, at: 6)
        r.setDown(true, at: 7)

        let out = r.withoutTheDownClimb()
        let line = try #require(LineEngine.read(holds: out.holds, starts: out.starts,
                                                finishes: out.finishes))
        #expect(!line.holds.contains(holds[6]))
        #expect(!line.holds.contains(holds[7]))
        let plan = try #require(BetaEngine.read(line: line, shape: .average)?.plan)
        for p in plan.states {
            for i in [p.leftHand, p.rightHand, p.leftFoot, p.rightFoot] where i >= 0 {
                #expect(line.holds[i] != holds[6] && line.holds[i] != holds[7])
            }
        }
    }
}
