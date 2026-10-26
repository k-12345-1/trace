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
            guard let s = out[i].pt(.rightShoulder), out[i].pt(.rightWrist) != nil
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

    /// A lock-off needs the other hand to be doing something, and katie0673
    /// has no stretch where a wrist is both tracked and moving for the two
    /// and a half seconds the finding asks for. climb0514 does: its right
    /// hand moves from 13.70s to 16.98s. So the lock-off is injected there,
    /// into the other arm, and the moving hand is left exactly as recorded.
    private func movingHandBase() throws -> [PoseFrame] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "climb0514", withExtension: "json"))
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        return MetricsEngine.ascent(PoseTracker.smooth(
            PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
    }

    /// Freeze the left hand on its hold and bend that elbow, which is what a
    /// climber locking off looks like: one hand stays put with the arm bent
    /// while the other hand goes somewhere.
    ///
    /// The elbow is placed on the perpendicular bisector of shoulder-to-wrist,
    /// where the angle at the elbow is `degrees` by construction: with equal
    /// legs, half that angle is the one subtended by half the span, so the
    /// offset from the midpoint is half the span times cot of half the angle.
    private func lockedOff(_ frames: [PoseFrame], from: Double, to: Double,
                           degrees: Double) -> [PoseFrame] {
        var out = frames
        var anchor: Joint?
        for i in out.indices where out[i].time >= from && out[i].time <= to {
            guard let s = out[i].pt(.leftShoulder) else { continue }
            if anchor == nil { anchor = out[i].joints[.leftWrist] }
            out[i].joints[.leftWrist] = anchor
            guard let w = out[i].pt(.leftWrist) else { continue }
            let dx = w.x - s.x, dy = w.y - s.y
            let c = max(hypot(dx, dy), 1e-9)
            let n = CGPoint(x: -dy / c, y: dx / c)
            let half = degrees / 2 * .pi / 180
            let offset = Double(c) / 2 * (cos(half) / sin(half))
            let mid = CGPoint(x: (s.x + w.x) / 2, y: (s.y + w.y) / 2)
            out[i].joints[.leftElbow] = Joint(x: Double(mid.x) + Double(n.x) * offset,
                                              y: Double(mid.y) + Double(n.y) * offset,
                                              confidence: 0.9)
        }
        return out
    }

    /// The same wing, on the left arm, so a stretch can be injected into both.
    private func wingedLeft(_ frames: [PoseFrame], from: Double, to: Double,
                            torso: Double, by: Double) -> [PoseFrame] {
        var out = frames
        var anchor: Joint?
        for i in out.indices where out[i].time >= from && out[i].time <= to {
            guard let s = out[i].pt(.leftShoulder), out[i].pt(.leftWrist) != nil
            else { continue }
            if anchor == nil { anchor = out[i].joints[.leftWrist] }
            out[i].joints[.leftWrist] = anchor
            guard let w = out[i].pt(.leftWrist) else { continue }
            let mid = CGPoint(x: (s.x + w.x) / 2, y: (s.y + w.y) / 2)
            let dx = w.x - s.x, dy = w.y - s.y
            let len = max(hypot(dx, dy), 1e-9)
            let sign: Double = dx >= 0 ? 1 : -1
            let n = CGPoint(x: -dy / len * sign, y: dx / len * sign)
            let push = torso * by
            out[i].joints[.leftElbow] = Joint(x: Double(mid.x) - Double(n.x) * push,
                                              y: Double(mid.y) - Double(n.y) * push,
                                              confidence: 0.9)
        }
        return out
    }

    /// Both elbows winged over the same stretch of a real clip.
    ///
    /// Flares are detected one arm at a time and pooled, so this is the shape
    /// that used to be counted twice: a climber who wings both arms for two
    /// and a half seconds was told about five. The merge is unit tested on
    /// spans in FlaredSecondsTests; this asks the same question of a real
    /// clip's frames, where the two arms are tracked independently and
    /// neither span comes out tidy.
    ///
    /// Four seconds in, not two. At two the left arm's geometry on this clip
    /// leaves the elbow too straight to clear the bar however hard it is
    /// pushed, so only one arm registers and the test passes whether or not
    /// the overlap is merged. It was written that way first and proved
    /// nothing, which is the failure mode a test like this has: it can look
    /// like it guards the fix while exercising a one-arm case.
    @Test func bothElbowsWingedAtOnceAreOneStretch() throws {
        let frames = try base()
        let torso = try #require(MetricsEngine.medianTorso(frames))
        let start = try #require(frames.first?.time) + 4
        let span = 2.5

        func winging(_ both: Bool) -> [PoseFrame] {
            let right = winged(frames, from: start, to: start + span, torso: torso, by: 0.6)
            return both ? wingedLeft(right, from: start, to: start + span, torso: torso, by: 0.6)
                        : right
        }

        let one = TechniqueEngine.read(frames: winging(false))
        let both = TechniqueEngine.read(frames: winging(true))

        // Without this the rest is vacuous: one arm merged with nothing is
        // the same number however the merge behaves.
        #expect(both.flares.count == 2,
                "only \(both.flares.count) arm span, so the overlap is not being tested")
        #expect(one.flaredSeconds > 0, "the one-arm wing did not register")

        // Two arms over one stretch is one stretch, and cannot cost more wall
        // clock than the stretch it is in.
        #expect(both.flareStretches.count == 1,
                "two arms over one stretch read as \(both.flareStretches.count) stretches")
        #expect(both.flaredSeconds <= span + 0.2,
                "two arms over \(span)s read as \(both.flaredSeconds)s")
        // And not less than one arm alone, which would mean the merge had
        // swallowed a span rather than overlapped it.
        #expect(both.flaredSeconds >= one.flaredSeconds - 0.01,
                "two arms read shorter than one: \(both.flaredSeconds) vs \(one.flaredSeconds)")

        // The sentence is the single-stretch one, because that is what
        // happened, however many arms were in it.
        let flare = try #require(FindingEngine.techniqueFindings(frames: winging(true))
            .first { $0.kind == .elbowsFlared })
        #expect(!flare.message.contains("stretches"),
                "one stretch was described as several: \(flare.message)")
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

    /// The lock-off is injected again, and why the clip stopped supplying one.
    ///
    /// This test used to run on katie0673 as recorded, on the strength of
    /// somebody watching 1.55-4.00s and writing down that her hands stay on
    /// the same pink hold with the left arm bent while she walks her feet up
    /// underneath. That description is accurate, and it is not a lock-off:
    /// hands, plural, on one hold is a rest. A lock-off is one arm holding
    /// while the other hand does something.
    ///
    /// What made the app call it one was the other hand. The detector asks
    /// whether the other hand is moving, and across that window katie0673's
    /// left wrist is not tracked at all in 95 frames of 150. An untracked
    /// hand read as not still, which read as moving, which was the whole of
    /// the evidence that she was locking off rather than resting. With an
    /// untracked hand treated as unknown the clip stops containing one, so
    /// the fault goes back to being injected, which is what this suite is
    /// for.
    @Test func aLockOffIsFoundWhenTheFaultIsPutIn() throws {
        let frames = try movingHandBase()

        // Untouched, this clip says nothing about lock-offs either.
        #expect(TechniqueEngine.read(frames: frames).longestLockOff == nil)

        // Inside the stretch where the right hand is really moving.
        let faulty = lockedOff(frames, from: 13.9, to: 16.9, degrees: 70)
        let reading = TechniqueEngine.read(frames: faulty)
        let held = try #require(reading.longestLockOff,
                                "an arm held bent for three seconds with the hand still, with the other hand moving, was not read as a lock-off")
        #expect(held.duration >= TechniqueEngine.lockOffHeld, "held for \(held.duration)s")
        #expect(held.start >= 13.5 && held.start <= 16.9,
                "the finding points at \(held.start)s, the fault is at 13.9s")

        // And it reaches the climber, not just the engine.
        let found = FindingEngine.techniqueFindings(frames: faulty)
        #expect(found.contains { $0.kind == .lockOffHeld },
                "the reading found it and no finding was made: \(found.map(\.kind))")
    }

    /// And the tolerance it turned on is a duration, so it means the same
    /// thing however fast the clip was filmed. Three frames meant three
    /// tenths of a second at ten frames a second and four hundredths at
    /// sixty, which is how a held position came to be split by noise.
    @Test func theRunToleranceIsADurationNotACount() {
        #expect(TechniqueEngine.tolerance > 0.1 && TechniqueEngine.tolerance < 1.0)
    }
}
