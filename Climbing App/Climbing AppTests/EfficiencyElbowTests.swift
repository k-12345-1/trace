import Testing
import Foundation
@testable import ClimbingApp

/// The efficiency rating and the findings have to mean the same thing by a
/// straight arm.
@Suite("Efficiency and the elbow")
struct EfficiencyElbowTests {

    private func cost(_ degrees: Double) -> Double {
        EfficiencyEngine.clamp((EfficiencyEngine.elbowFloor - degrees)
                               / (EfficiencyEngine.elbowFloor - EfficiencyEngine.elbowCeiling))
    }

    /// An arm the findings do not call bent must not be charged as bent. Seen
    /// from the floor a straight resting arm reads about a hundred and fifty,
    /// which is why the finding's threshold sits where it does.
    @Test func anArmTheFindingsAcceptCostsNothing() {
        #expect(cost(166) == 0)
        #expect(cost(155) == 0)
        #expect(cost(150) == 0)
    }

    /// And one they do call bent costs something real.
    @Test func anArmTheFindingsRejectCosts() {
        #expect(cost(FindingEngine.bentArmsBelow) > 0.2)
        #expect(cost(120) > 0.5)
        #expect(cost(93) == 1)
    }

    /// The coupling, so the two cannot drift apart again: nothing is charged
    /// above the angle the findings are happy with, and everything below
    /// their threshold is charged.
    @Test func theTwoEnginesAgree() {
        #expect(EfficiencyEngine.elbowFloor > FindingEngine.bentArmsBelow)
        #expect(EfficiencyEngine.elbowCeiling < FindingEngine.bentArmsBelow)
    }
}
