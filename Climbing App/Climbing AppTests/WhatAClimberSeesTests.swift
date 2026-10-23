import Testing
import Foundation
@testable import ClimbingApp

/// Everything a climber is shown for every fixture, pinned word for word.
///
/// Twice in one day a change moved a number a climber reads and nobody
/// noticed until later. The bent-arm finding's window moved from 2.71-3.90s
/// to 7.51-8.49s when its scorer was corrected, which was intended. Lowering
/// `footAdjustDistance` to stop two real moves between holds being called
/// repositioning also added those moves to the step count, which was not: it
/// took climb0514's high step message from "3 of 5 foot moves" to "3 of 7"
/// and its severity from costly to minor, and that was found two commits
/// afterwards by re-running a film.
///
/// Both changes were right. Neither was visible at the time it was made.
/// Every engine here is well covered, and the thing that was not covered is
/// the only thing a climber actually reads.
///
/// So this holds the grade, the severity, the title, the window and the
/// sentence for every finding on every fixture. It is deliberately brittle.
/// When it fails, the diff is the change in what somebody is being told, and
/// the question to ask is whether that change was meant.
///
/// What it does not do is worth saying as plainly as what it does. It catches
/// changed output. It does not catch unverified output. Updating the list
/// makes it pass whether or not anybody re-watched the clip, so the failure
/// message says to, and says which part gets forgotten: the things that newly
/// entered a count rather than the things that were already in it.
@Suite("What a climber is shown")
struct WhatAClimberSeesTests {

    private final class BundleToken {}

    private static let clips = ["climb0514", "katie0672", "katie0673", "katie0674",
                                "katie0675", "katie0676", "realclimb"]

    /// One line per thing shown: the grade, then each finding.
    private func shown(_ name: String) throws -> [String] {
        let bundle = Bundle(for: BundleToken.self)
        guard let url = bundle.url(forResource: name, withExtension: "json") else { return [] }
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        let frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let m = MetricsEngine.compute(frames: frames)
        guard m.isTrustworthy else { return ["\(name) | declined"] }
        let climbing = MetricsEngine.ascent(frames)
        let findings = FindingEngine.findings(from: m, frames: climbing)
        let climb = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                          label: name, metrics: m, findings: findings, frames: frames)
        var out = ["\(name) | \(EfficiencyEngine.read(climb)?.grade.label ?? "none")"]
        for f in findings {
            // The window too, to a tenth. Each of these was checked by
            // watching that stretch of the clip, and most of the sentences
            // carry no time in them, so without this a finding could move to
            // a moment nobody has looked at and read identically.
            out.append(String(format: "%@ | %@ | %@ | %.1f-%.1fs | %@", name,
                              f.severity.label, f.kind.title, f.start, f.end, f.message))
        }
        return out
    }

    /// Each window here is a stretch that was watched. The times are part of
    /// the pin for that reason: most of these sentences carry no time in
    /// them, so without them a finding could slide to a moment nobody has
    /// looked at and still read identically.
    private static let expected: [String] = [
        "climb0514 | Efficient",
        "climb0514 | Moderate | Catching outside the deadpoint | 17.1-18.3s | On 2 of 2 dynamic moves your hand arrived early, still driving upward into the hold. Wait for the top of the arc, where you are weightless, and take it there.",
        "climb0514 | Minor | Stepping too high | 6.4-7.6s | 3 of 7 foot moves landed near hip height.",
        "katie0672 | Very efficient",
        "katie0673 | Very efficient",
        "katie0673 | Minor | Holding a lock-off | 1.5-4.0s | Your arm stayed bent with the hand still on its hold for 2.5 seconds.",
        "katie0674 | Mixed",
        "katie0674 | Dominant | Bent arms while static | 7.5-8.5s | At 0:07 your arms sat at about 83 degrees while you were still, for 1.0 seconds.",
        "katie0675 | declined",
        "katie0676 | Efficient",
        "katie0676 | Minor | Imprecise feet | 12.1-13.6s | You repositioned a foot after placing it 3 times across 3 moves.",
        "realclimb | Inefficient",
        "realclimb | Costly | Stepping too high | 7.7-8.9s | 2 of 3 foot moves landed near hip height.",
        "realclimb | Moderate | Bent arms while static | 12.2-13.4s | At 0:12 your arms sat at about 46 degrees while you were still, for 1.1 seconds.",
        "realclimb | Moderate | Holding a lock-off | 10.3-14.3s | Your arm stayed bent with the hand still on its hold for 4.0 seconds.",
        "realclimb | Minor | Weight hanging off your arms | 8.0-9.2s | While you were still, your hips hung most of a hip width to the left of your feet instead of over them.",
    ]

    @Test func nothingAClimberReadsHasChanged() throws {
        var actual: [String] = []
        for name in Self.clips { actual += try shown(name) }

        let gone = Self.expected.filter { !actual.contains($0) }
        let fresh = actual.filter { !Self.expected.contains($0) }
        for line in gone { Issue.record("no longer shown: \(line)") }
        for line in fresh { Issue.record("now shown: \(line)") }
        #expect(gone.isEmpty && fresh.isEmpty, """
            What a climber is told has changed.

            This test catches changed output. It cannot catch unverified
            output, and those are not the same thing. Updating the list makes
            it pass whether or not anybody has looked at the clip again.

            So before updating a line: open the window it names and watch it.
            If a count changed, watch the things newly inside the count, not
            only the ones that were already there. That is the mistake this
            note exists for. Lowering footAdjustDistance took climb0514 from
            "3 of 5 foot moves landed near hip height" to "3 of 7" and its
            severity from costly to minor; the three high steps had been
            filmed and the two steps that newly entered the denominator had
            not, and nothing failed, because the share was the only thing that
            moved and it moved correctly.
            """)
    }
}
