import Testing
import Foundation
@testable import ClimbingApp

/// Every number a finding says out loud has to be the number its detector
/// measured.
///
/// Four times in one day an engine was corrected and the sentence beside it
/// was left describing the old behaviour: the efficiency caveat after the
/// waste pair began to be charged once, the grip caveat after the hand pose
/// was measured, and the flared elbow message after its condition was
/// replaced. The engines are well covered by tests and the prose was covered
/// nowhere, so the prose is where the stale claims collected.
///
/// This walks every finding the fixtures produce and checks the figures in
/// its sentence against the metrics the finding was built from. It cannot
/// check that the words are the right words. It can check that the numbers
/// are not somebody else's.
@Suite("A finding says the numbers it measured")
struct MessageNumbersTests {

    private final class BundleToken {}
    private static let clips = ["climb0514", "katie0672", "katie0673",
                                "katie0674", "katie0676", "realclimb"]

    private func clip(_ name: String) throws -> [PoseFrame] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json"))
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
    }

    /// The decimals in a sentence, for the ones said to a tenth.
    private func tenths(in text: String) -> [Double] {
        text.split(whereSeparator: { !$0.isNumber && $0 != "." })
            .compactMap { Double($0) }
    }

    /// The digits in a sentence, in the order they are said.
    private func numbers(in text: String) -> [Int] {
        text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
    }

    @Test func everyFindingSaysItsOwnNumbers() throws {
        var checked = 0
        for name in Self.clips {
            let frames = try clip(name)
            let m = MetricsEngine.compute(frames: frames)
            guard m.isTrustworthy else { continue }
            let climbing = MetricsEngine.ascent(frames)
            let t = TechniqueEngine.read(frames: climbing)

            for f in FindingEngine.findings(from: m, frames: climbing) {
                let said = numbers(in: f.message)
                let where_ = "\(name) \(f.kind)"
                switch f.kind {
                case .bentArms:
                    // The angle the sentence quotes is the angle over the
                    // window the sentence sends you to, not the average over
                    // the whole climb. Quoting the climb-wide average while
                    // naming one moment is what this used to pin: on
                    // katie0673 it would have said a hundred and fifty
                    // degrees about a stretch where the holding arm was at
                    // eighty.
                    let window: FindingEngine.Window = (start: f.start, end: f.end)
                    let local = FindingEngine.staticElbowAngle(in: window, frames: climbing)
                    let expected = Int((local ?? m.staticElbowAngle).rounded())
                    #expect(said.contains(expected),
                            "\(where_) says \(said), the angle over \(f.start)-\(f.end) is \(expected)")
                case .impreciseFeet:
                    #expect(said.contains(m.footAdjustments),
                            "\(where_) says \(said), the count is \(m.footAdjustments)")
                case .wandering:
                    let share = Int(((m.moveWaste ?? 0) * 100).rounded())
                    #expect(said.contains(share), "\(where_) says \(said), the share is \(share)")
                case .hesitation:
                    #expect(said.contains(m.pauseCount),
                            "\(where_) says \(said), the stops are \(m.pauseCount)")
                case .highStep:
                    #expect(said.contains(t.highSteps.count) && said.contains(t.steps.count),
                            "\(where_) says \(said), the steps are \(t.highSteps.count) of \(t.steps.count)")
                case .mistimedDynamics:
                    #expect(said.contains(m.deadpointOffsets.count),
                            "\(where_) says \(said), there are \(m.deadpointOffsets.count) dynamic moves")
                case .lockOffHeld:
                    // Said to a tenth, so the sentence reads "4.0 seconds"
                    // for 3.95 and the whole part alone is not the test.
                    #expect(tenths(in: f.message).contains(where: {
                        abs($0 - t.lockOffHeldSeconds) < 0.06
                    }), "\(where_) says \(f.message), it was held \(t.lockOffHeldSeconds)s")
                case .elbowsFlared:
                    #expect(tenths(in: f.message).contains(where: {
                        abs($0 - t.flaredSeconds) < 0.06
                    }), "\(where_) says \(f.message), it was \(t.flaredSeconds)s")
                default:
                    break   // kinds whose sentence carries no measured figure
                }
                checked += 1
            }
        }
        // Five. Three kinds that used to appear on these fixtures have gone
        // silent, each for a reason written down in the fixtures README: the
        // held lock-off, when the stillness it depends on was read at the
        // timescale its bar was set for; the mistimed deadpoint, when hand
        // landings stopped being reported up to 433ms late; and the imprecise
        // feet, which fell under its bar when the landing fix found one more
        // reach on katie0676. Each still says its own numbers, and the
        // injected cases cover the two that can be injected.
        #expect(checked >= 5, "only \(checked) findings were checked; the fixtures lost clips")
    }

    /// And no finding says nothing. A sentence with no figures in it has to be
    /// one of the kinds that genuinely has none to give.
    @Test func aFindingWithNoNumbersIsOneThatHasNone() throws {
        // These say an amount in words on purpose. "Most of a hip width" is a
        // thing a climber can picture; "0.84 hip widths" is a thing they can
        // only believe, and the measurement does not carry that precision.
        let wordy: Set<LeakKind> = [.lurchy, .unopposed, .wandering, .weightOnArms]
        for name in Self.clips {
            let frames = try clip(name)
            let m = MetricsEngine.compute(frames: frames)
            guard m.isTrustworthy else { continue }
            for f in FindingEngine.findings(from: m, frames: MetricsEngine.ascent(frames)) {
                if numbers(in: f.message).isEmpty {
                    #expect(wordy.contains(f.kind),
                            "\(name) \(f.kind) says nothing measurable: \(f.message)")
                }
            }
        }
    }
}
