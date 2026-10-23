import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// Neither the flared elbow nor the held lock-off has ever been seen to fire,
/// because no clip in the fixtures contains one. That leaves a real gap: the
/// geometry is tested on hand-built poses, but nothing has shown the whole
/// path firing, from a tracked clip through TechniqueEngine and FindingEngine
/// to a finding on a screen.
///
/// So the fault is put into a real climb. The base is a clip the app tracked
/// itself, with its own noise, its own frame rate and its own gaps, and one
/// thing changed: for a couple of seconds an elbow is pushed out past the bar,
/// or an arm is held bent with the hand still. Everything else is the real
/// recording. If the detector does not fire on that, it would not fire on a
/// climber who really did it.
@Suite("The silent findings fire when the fault is put in front of them")
struct InjectedFaultTests {

    private final class BundleToken {}

    private func base() throws -> [PoseFrame] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "katie0673", withExtension: "json"))
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return MetricsEngine.ascent(PoseTracker.smooth(
            PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
    }

    /// Push the right elbow off the shoulder-to-wrist line, on the upward
    /// side, and freeze the hand where it is, which is what a climber doing
    /// this looks like: the hand is on a hold and the elbow is winged.
    private func winged(_ frames: [PoseFrame], from: Double, to: Double,
                        torso: Double, by: Double) -> [PoseFrame] {
        var out = frames
        var anchor: Joint?
        for i in out.indices where out[i].time >= from && out[i].time <= to {
            guard let s = out[i].pt(.rightShoulder), let w0 = out[i].pt(.rightWrist)
            else { continue }
            if anchor == nil { anchor = out[i].joints[.rightWrist] }
            // The hand stays put on its hold.
            out[i].joints[.rightWrist] = anchor
            guard let w = out[i].pt(.rightWrist) else { continue }
            // Halfway along, then pushed off the line on the upward side.
            let mid = CGPoint(x: (s.x + w.x) / 2, y: (s.y + w.y) / 2)
            let dx = w.x - s.x, dy = w.y - s.y
            let len = max(hypot(dx, dy), 1e-9)
            // The normal that `elbowOffLine` reads as upward.
            let sign: Double = dx >= 0 ? 1 : -1
            let n = CGPoint(x: -dy / len * sign, y: dx / len * sign)
            let push = torso * by
            out[i].joints[.rightElbow] = Joint(x: Double(mid.x) - Double(n.x) * push,
                                               y: Double(mid.y) - Double(n.y) * push,
                                               confidence: 0.9)
        }
        return out
    }

    @Test func aWingedElbowOnARealClipIsFound() throws {
        let frames = try base()
        let torso = try #require(MetricsEngine.medianTorso(frames))
        let start = try #require(frames.first?.time) + 2

        // Untouched, this clip says nothing about elbows.
        #expect(TechniqueEngine.read(frames: frames).flaredSeconds == 0)

        let faulty = winged(frames, from: start, to: start + 2.5, torso: torso, by: 0.6)
        let reading = TechniqueEngine.read(frames: faulty)
        #expect(reading.flaredSeconds >= TechniqueEngine.flareHeld,
                "a winged elbow held for two and a half seconds read as \(reading.flaredSeconds)s")

        // And it reaches the climber, not just the engine.
        let found = FindingEngine.techniqueFindings(frames: faulty)
        #expect(found.contains { $0.kind == .elbowsFlared },
                "the reading found it and no finding was made: \(found.map(\.kind))")
        let flare = try #require(found.first { $0.kind == .elbowsFlared })
        #expect(flare.start >= start - 1 && flare.start <= start + 2.5,
                "the finding points at \(flare.start)s, the fault is at \(start)s")

        // And it describes what was measured. The sentence used to say the
        // elbow sat above its shoulder with the hand below it, which is the
        // condition that was replaced for being nearly impossible, and it
        // would have been read by whoever first triggered this finding.
        let said = flare.message.lowercased()
        #expect(said.contains("line from your shoulder to your hand"),
                "the message does not describe what the detector measures: \(flare.message)")
        #expect(!said.contains("above its shoulder"),
                "the message still describes the old condition: \(flare.message)")
    }

    /// The lock-off needs no injection any more.
    ///
    /// It did when this suite was written, and the attempt is what found the
    /// reason it had never fired: the run tolerance in `spans` was three
    /// frames rather than three tenths of a second, so at the rate the app
    /// really tracks it was a twenty-fifth of a second and any scattered bad
    /// frame ended a held position. With that corrected the finding fires on
    /// the clip as recorded.
    ///
    /// Checked against the footage: from 1.55 to 4.00 seconds her hands stay
    /// on the same pink hold with the left arm bent while she walks her feet
    /// up underneath, which is a bent arm held still on its hold, which is
    /// what the finding says.
    @Test func aRealLockOffIsFoundOnTheClipAsRecorded() throws {
        let frames = try base()
        let reading = TechniqueEngine.read(frames: frames)
        let held = try #require(reading.longestLockOff)
        #expect(held.duration >= TechniqueEngine.lockOffHeld,
                "held for \(held.duration)s")
        #expect(held.start > 1.0 && held.start < 2.5,
                "the lock-off is at 1.5s on this clip; found \(held.start)s")
        #expect(FindingEngine.techniqueFindings(frames: frames).contains { $0.kind == .lockOffHeld })
    }

    /// And the tolerance it turned on is a duration, so it means the same
    /// thing however fast the clip was filmed. Three frames meant three
    /// tenths of a second at ten frames a second and four hundredths at
    /// sixty, which is how a held position came to be split by noise.
    @Test func theRunToleranceIsADurationNotACount() {
        #expect(TechniqueEngine.tolerance > 0.1 && TechniqueEngine.tolerance < 1.0)
    }
}
