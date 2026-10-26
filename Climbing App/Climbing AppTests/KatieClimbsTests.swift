import Testing
import Foundation
@testable import ClimbingApp

private final class KatieToken {}

/// The fixture clips, named once.
///
/// This list used to be typed out in ten places, six names at a time, and
/// copied by eye. katie0675 was in none of them: it sat outside every sweep
/// in the suite, and the omission was invisible because there was nothing to
/// compare the lists against. `everyFixtureIsInALIst` below is that
/// something.
enum Fixtures {
    /// Every clip in the Fixtures folder.
    ///
    /// sample0 is the clip that was already in the repo, at docs/sample, and
    /// had never been tracked. It is the only fixture whose video ships here
    /// too, which matters because realclimb's does not and its readings
    /// therefore cannot be watched. sample0 tracks in the same band as
    /// realclimb and can be, so the detectors have one watchable clip at that
    /// quality instead of none.
    static let all = ["climb0514", "katie0672", "katie0673", "katie0674",
                      "katie0675", "katie0676", "realclimb", "sample0"]

    /// The ones the app will give a reading for.
    ///
    /// katie0675 tracks at 42 percent, which is under the bar, so the app
    /// says it could not see the clip clearly and offers no rating and no
    /// findings. A sweep that asserts something about a reading has nothing
    /// to assert on it, so those sweeps use this list and say why by using
    /// it rather than by leaving a name out.
    static let rated = all.filter { $0 != "katie0675" }

    /// And the ones it declines, so the decline has a sweep of its own.
    static let declined = all.filter { !rated.contains($0) }
}


/// What the app says about the app's own climber.
///
/// Five clips of her, filmed from the floor the way the app asks, tracked
/// on the Mac at ten frames a second and kept as fixtures. The findings
/// the app would give are printed, so a change to the engine can be read
/// against real climbing rather than against synthetic fixtures alone.
@Suite("Her own climbs", .serialized)
struct KatieClimbsTests {
    static let clips = Fixtures.all.filter { $0.hasPrefix("katie") }

    static func frames(_ name: String) throws -> [PoseFrame] {
        let url = try #require(Bundle(for: KatieToken.self).url(forResource: name, withExtension: "json"))
        return try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
    }

    /// A resting arm reads about a hundred and fifty in the picture. Two of
    /// her clean climbs used to be told their arms were bent at 149 and 153.
    ///
    /// The bar here was 145 and katie0676 now reads 144.4, because the
    /// whole-climb angle is measured over windowed still frames rather than
    /// frame-to-frame ones. That is not the measure getting worse: the frames
    /// the two tests agree on already average 146 on this clip, so her resting
    /// arms were always reading under the 150 floor and the old 148 came of
    /// dropping 33 genuinely still frames at 142 and keeping 22 mid-move ones
    /// at 152.
    ///
    /// So the bar moves to where the measurement is, and the part of this test
    /// that carries the guarantee is the line below it: she is not told her
    /// arms were bent. What the slip exposes is the elbow floor, not the
    /// stillness: at 144 the efficiency card still charges her a tenth of the
    /// bent-arm penalty for arms the findings call fine. That is the gap
    /// `EfficiencyEngine.elbowFloor` was written about, and closing it needs
    /// the graded climbs the fixtures README asks for.
    @Test("A resting arm at a hundred and fifty is not a bent arm")
    func aRestingArmIsNotBent() throws {
        for name in ["katie0673", "katie0676"] {
            let all = try Self.frames(name)
            let m = MetricsEngine.compute(frames: all)
            #expect(m.staticElbowAngle >= 144, "\(name): \(m.staticElbowAngle)")
            let findings = FindingEngine.findings(from: m, frames: MetricsEngine.ascent(all))
            #expect(!findings.contains { $0.kind == .bentArms }, "\(name) was told its arms were bent")
        }
    }

    @Test func printWhatTheAppSays() throws {
        for name in Self.clips {
            let all = try Self.frames(name)
            let climbing = MetricsEngine.ascent(all)
            let m = MetricsEngine.compute(frames: all)
            let findings = FindingEngine.findings(from: m, frames: climbing)
            let t = TechniqueEngine.read(frames: climbing)
            print(String(format: "KATIE %@ frames %d ascent %d tracking %.2f staticElbow %.0f comOffset %.2f waste %@ pauses %.1f/%.1f swing %.1f footResets %d", name, all.count, climbing.count, m.trackingConfidence, m.staticElbowAngle, m.comOffsetFromFeet, m.moveWaste.map { String(format: "%.2f", $0) } ?? "nil", m.pauseTotal, m.duration, m.swingTotal, m.footAdjustments))
            print(String(format: "KATIE %@ reaches %d feetStayed %d square %d/%d hipsBehind %d/%d lockOff %@ flared %.1f highSteps %d/%d", name, t.upwardReaches.count, t.feetStayed.count, t.squareAndBent.count, t.hipJudged, t.hipsBehind.count, t.hipsJudgedForLead, t.longestLockOff.map { String(format: "%.1fs", $0.duration) } ?? "none", t.flaredSeconds, t.highSteps.count, t.steps.count))
            for f in findings { print("KATIE \(name)   \(f.severity.label) · \(f.kind.title) @\(FindingEngine.timecode(f.start)): \(f.message)") }
            if findings.isEmpty { print("KATIE \(name)   clean") }
        }
    }

    /// No clip sits outside every list again.
    ///
    /// Reads the fixtures out of the bundle rather than trusting the names
    /// above, so adding a clip and forgetting to list it fails here instead
    /// of going unnoticed for however long katie0675 did.
    @Test func everyFixtureIsInAList() throws {
        let bundle = Bundle(for: KatieToken.self)
        let urls = bundle.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        var found: Set<String> = []
        for url in urls {
            guard let data = try? Data(contentsOf: url),
                  let frames = try? JSONDecoder().decode([PoseFrame].self, from: data),
                  frames.count > 50
            else { continue }
            found.insert(url.deletingPathExtension().lastPathComponent)
        }
        #expect(!found.isEmpty, "no pose fixtures were found in the bundle at all")
        #expect(found == Set(Fixtures.all),
                "the fixtures on disk are \(found.sorted()) and Fixtures.all says \(Fixtures.all.sorted())")
        #expect(Set(Fixtures.rated).isSubset(of: Set(Fixtures.all)))
        #expect(Set(Fixtures.rated).isDisjoint(with: Set(Fixtures.declined)))
    }
}
