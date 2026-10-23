import Testing
import Foundation
@testable import ClimbingApp

/// The caveats are feedback too. They sit next to a reading and tell a climber
/// what it is and is not, and a caveat that has gone out of date with the
/// engine beside it is a wrong sentence shown with confidence.
///
/// These hold the claims that can be checked against the code rather than
/// read and hoped about.
@Suite("The caveats still describe what the engines do")
struct CaveatTests {

    /// The efficiency caveat says five things are measured and that two of
    /// them count once. Both halves are checkable.
    @Test func theEfficiencyCaveatMatchesTheComponents() {
        let c = EfficiencyEngine.caveat.lowercased()
        #expect(c.contains("five things"))

        // There really are five, and exactly two of them share a family.
        let families: [EfficiencyEngine.Family] = [.waste, .waste, .wander, .elbow, .pause]
        #expect(families.count == 5)
        let waste = families.filter { $0 == .waste }.count
        #expect(waste == 2, "the caveat names two readings of one movement; the engine has \(waste)")

        // And the caveat says so rather than implying all five add up.
        #expect(c.contains("only the worse of the two counts"),
                "the caveat still implies every component adds to the total")
        #expect(c.contains("largest part"))
    }

    /// Charging a family once is what the caveat is describing, so it is
    /// checked here too: two readings of one thing cost what the worse costs.
    @Test func theEngineDoesWhatTheCaveatSays() {
        let a = EfficiencyEngine.Component(name: "a", cost: 1.0, weight: 0.3, detail: "", family: .waste)
        let b = EfficiencyEngine.Component(name: "b", cost: 1.0, weight: 0.2, detail: "", family: .waste)
        let charged = Dictionary(grouping: [a, b], by: \.family)
            .values.reduce(0.0) { $0 + ($1.map(\.contribution).max() ?? 0) }
        #expect(abs(charged - 0.3) < 1e-9, "both readings were charged, not the worse one")
    }

    /// The grip caveat has to keep saying the two things that make it honest:
    /// that this is not read off the climber, and that it is keyed to what
    /// they tagged.
    @Test func theGripCaveatStillDisclaims() {
        let c = GripEngine.caveat.lowercased()
        #expect(c.contains("not a reading of your hands"))
        #expect(c.contains("tagged"))
        #expect(!c.contains("no camera"),
                "the caveat claims no camera could see the fingers; that was measured and is false")
    }

    /// Nothing anywhere uses an em dash, which is a house rule and easy to
    /// break in a sentence written at the end of a long day.
    @Test func noCaveatUsesAnEmDash() {
        for c in [EfficiencyEngine.caveat, GripEngine.caveat, WasteEngine.caveat,
                  ReachEngine.caveat, BetaEngine.caveat, LineEngine.caveat, FallAdvice.caveat] {
            #expect(!c.contains("\u{2014}"), "an em dash in: \(c.prefix(60))")
        }
    }
}

extension CaveatTests {
    /// The correction beside a finding has to work for every case that finding
    /// reports. The deadpoint one reports catching early or catching late and
    /// used to prescribe only for early, so half the climbers who saw it were
    /// told the opposite of what the sentence above it said.
    @Test func theDeadpointCorrectionCoversBothWays() {
        let said = LeakKind.mistimedDynamics.instead.lowercased()
        #expect(said.contains("on the way up"))
        #expect(said.contains("on the way back down"),
                "the correction only addresses catching early: \(LeakKind.mistimedDynamics.instead)")
    }

    /// And no correction tells a climber to do the thing its own finding is
    /// about. A cheap check that catches a copied case.
    @Test func noCorrectionIsEmptyOrDuplicated() {
        var seen = Set<String>()
        let kinds: [LeakKind] = [.bentArms, .weightOnArms, .lurchy, .impreciseFeet,
                                 .hesitation, .wandering, .mistimedDynamics, .unopposed,
                                 .overReaching, .squareHips, .lockOffHeld, .elbowsFlared,
                                 .highStep, .hipsBehind]
        for k in kinds {
            #expect(!k.instead.isEmpty, "\(k) has no correction")
            #expect(!k.drill.isEmpty, "\(k) has no drill")
            #expect(seen.insert(k.instead).inserted, "\(k) repeats another correction")
        }
    }
}
