import Testing
import Foundation
@testable import ClimbingApp

/// The grade and the findings are shown on the same screen, about the same
/// climb, and they must not argue with each other.
///
/// The cut points on the cost were inherited rather than derived, and tuning
/// them against a handful of clips would only move the taste from one place to
/// another. This pins them to something a reader would actually notice: a page
/// that names a costly leak above the word "efficient" is contradicting
/// itself, whatever the arithmetic says. Checked over every tracked clip in
/// the bundle, so a future retune cannot quietly break the relationship.
@Suite("The grade does not contradict the findings")
struct GradeAgreesTests {

    private final class BundleToken {}

    private func clip(_ name: String) throws -> [PoseFrame]? {
        let bundle = Bundle(for: BundleToken.self)
        guard let url = bundle.url(forResource: name, withExtension: "json") else { return nil }
        let frames = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
    }

    private static let names = ["climb0514", "katie0672", "katie0673", "katie0674",
                                "katie0675", "katie0676", "realclimb"]

    /// The cap only ever takes a grade away, and only for a leak the cost is
    /// made of.
    @Test func theCapIsOnlyEverDownwardAndOnlyForLeaks() {
        let costlyLeak = Finding(kind: .bentArms, severity: .costly, start: 0, end: 1, message: "")
        let costlyTechnique = Finding(kind: .highStep, severity: .costly, start: 0, end: 1, message: "")
        #expect(EfficiencyEngine.capped(.veryEfficient, by: [costlyLeak]) == .mixed)
        #expect(EfficiencyEngine.capped(.veryEfficient, by: [costlyTechnique]) == .veryEfficient)
        #expect(EfficiencyEngine.capped(.veryInefficient, by: [costlyLeak]) == .veryInefficient)
        #expect(EfficiencyEngine.capped(.veryEfficient, by: []) == .veryEfficient)
    }

    @Test func aCostlyLeakIsNeverCalledEfficient() throws {
        var read = 0
        for name in Self.names {
            guard let frames = try clip(name) else { continue }
            let m = MetricsEngine.compute(frames: frames)
            // An untrustworthy clip is not graded at all, which is its own
            // correct answer and nothing to check here.
            guard m.isTrustworthy else { continue }
            let findings = FindingEngine.findings(from: m, frames: MetricsEngine.ascent(frames))
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: findings, frames: frames)
            guard let reading = EfficiencyEngine.read(climb) else { continue }
            read += 1

            // Only the findings that are readings of something the cost
            // charges. A high step or a late catch is worth telling a climber
            // about and says nothing about where their effort went, so it
            // must not move a grade about where their effort went. climb0514
            // is the case: six frames of steady controlled movement, a cost
            // of 0.128, and a costly high step.
            let worst = findings.filter { EfficiencyEngine.gradedKinds.contains($0.kind) }
                .map(\.severity).max() ?? .negligible
            if worst >= .costly {
                #expect(reading.grade.rawValue <= 3,
                        "\(name) shows a \(worst.label) finding and grades \(reading.grade.label)")
            }
            // And the top of the scale is for a climb with nothing named on
            // it. climb0514 used to take it while showing two moderate
            // findings, because neither of them feeds a cost component: the
            // grade is built from five things and the findings are fourteen.
            if worst >= .moderate {
                #expect(reading.grade != .veryEfficient,
                        "\(name) shows a \(worst.label) finding and still grades \(reading.grade.label)")
            }
            // And the other way: a climb nothing was found wrong with should
            // not be told it climbed badly.
            if findings.isEmpty {
                #expect(reading.grade.rawValue >= 4,
                        "\(name) has no findings and grades \(reading.grade.label)")
            }
        }
        #expect(read >= 6, "only \(read) clips were graded; the bundle lost fixtures")
    }

    /// The worst component named under the grade has to be the one the grade is
    /// mostly about, or naming it is decoration.
    @Test func theNamedComponentIsTheLargestPartOfTheCost() throws {
        for name in Self.names {
            guard let frames = try clip(name) else { continue }
            let m = MetricsEngine.compute(frames: frames)
            guard m.isTrustworthy else { continue }
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: [], frames: frames)
            guard let reading = EfficiencyEngine.read(climb), let worst = reading.worst else { continue }
            for part in reading.components {
                #expect(part.contribution <= worst.contribution + 1e-9,
                        "\(name): \(part.name) costs more than the named \(worst.name)")
            }
        }
    }

    /// Every band of the scale is reachable. A cut past what the cost can ever
    /// come to is a grade nobody can be given.
    @Test func everyGradeCanBeReached() {
        // The most any climb can be charged is one per family, and the cost is
        // divided by the same thing, so a climb with everything at its ceiling
        // comes to exactly one.
        #expect(EfficiencyEngine.cuts.allSatisfy { $0 < 1 })
        #expect(EfficiencyEngine.cuts == EfficiencyEngine.cuts.sorted())
        #expect(EfficiencyEngine.grade(for: 0) == .veryEfficient)
        #expect(EfficiencyEngine.grade(for: 1) == .veryInefficient)
        // The worst band is not a sliver of the scale.
        let last = try! #require(EfficiencyEngine.cuts.last)
        #expect(1 - last > 0.2, "the worst grade only covers \(1 - last) of the scale")
    }

    /// The cap never changes a grade on this footage, so the cut points decide
    /// every label a climber is shown.
    ///
    /// Worth pinning both ways. If the cap starts binding, the grades stop
    /// being purely a function of numbers nobody has justified, which is an
    /// improvement somebody should notice. If it stops being tested because
    /// the fixtures changed, that is worth noticing too.
    @Test func theCapIsNotCurrentlyDeciding() throws {
        for name in Self.names {
            guard let frames = try clip(name) else { continue }
            let m = MetricsEngine.compute(frames: frames)
            guard m.isTrustworthy else { continue }
            let findings = FindingEngine.findings(from: m, frames: MetricsEngine.ascent(frames))
            let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                              label: name, metrics: m, findings: findings, frames: frames)
            guard let eff = EfficiencyEngine.read(climb) else { continue }
            #expect(eff.grade == EfficiencyEngine.grade(for: eff.cost),
                    "\(name): the cap now lowers the grade; the cut points are no longer deciding alone")
        }
    }
}
