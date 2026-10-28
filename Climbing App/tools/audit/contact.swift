import Foundation
import CoreGraphics

/// When did the hand actually arrive on the hold?
///
/// `ReachEngine.settles` reports the landing by walking back from where a
/// windowed reading first says the hand is quiet, through frames whose
/// *frame-to-frame* speed is below `settleSpeed`. That is the same mismatch
/// the stillness test had: at the rate the app tracks, a hand sitting still
/// reads well above that bar frame to frame, so there is usually nothing to
/// walk back through and the contact stays where the smoothing put it. The
/// comment in `settles` predicts exactly this and nobody measured it.
///
/// On a deadpoint the landing time is the whole measurement, so this prints,
/// per contact, where the window put it, where the walk-back moved it to,
/// and where the hand first arrived within a hand's width of where it ended
/// up, which is a question about position and so has no noise floor.
///
/// CONTACT=clip
enum Contact {
    static let arrived = 0.15   // torsos, about a hand's width

    static func run(_ name: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw)
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let times = f.map(\.time)
        print("\n── \(name): when each hand arrived ──")
        print(String(format: "   settleSpeed %.2f torsos/s, arrival radius %.2f torsos",
                     ReachEngine.settleSpeed, arrived))
        for hand in [JointID.leftWrist, JointID.rightWrist] {
            let sharp = ReachEngine.jointSpeeds(of: hand, in: f, times: times, torso: torso)
            for s in ReachEngine.settles(of: hand, in: f, torso: torso) {
                guard let landed = f[s.to].pt(hand) else { continue }
                // Where the hand first got within a hand's width of where it
                // ended up, searching back no further than the launch.
                var first = s.to
                var k = s.to
                while k > s.from {
                    guard let p = f[k].pt(hand) else { k -= 1; continue }
                    if MetricsEngine.distance(p, landed) / torso <= arrived { first = k } else { break }
                    k -= 1
                }
                // How many frames before s.to were already under the bar on
                // the sharp reading, which is what the walk-back can use.
                var walkable = 0
                var j = s.to
                while j > s.from + 1, j - 1 < sharp.count, sharp[j - 1] < ReachEngine.settleSpeed {
                    walkable += 1; j -= 1
                }
                print(String(format: """
                      %@ launch %5.2f  reported %5.2f  first within radius %5.2f  \
                    (%+4.0fms)  walk-back had %d frames
                    """,
                    hand == .leftWrist ? "left " : "right",
                    times[s.from], times[s.to], times[first],
                    1000 * (times[first] - times[s.to]), walkable))
            }
        }
    }
}

extension Contact {
    /// Did the hand end higher than it started? y grows downward.
    static func rises(_ name: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw)
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let times = f.map(\.time)
        print("\n── \(name): did each hand move go up? ──")
        for hand in [JointID.leftWrist, JointID.rightWrist] {
            for s in ReachEngine.settles(of: hand, in: f, torso: torso) {
                guard let a = f[s.from].pt(hand), let b = f[s.to].pt(hand) else { continue }
                let rise = Double(a.y - b.y) / torso
                print(String(format: "  %@ %5.2f -> %5.2f  rise %+.2f torsos  %@",
                             hand == .leftWrist ? "left " : "right",
                             times[s.from], times[s.to], rise,
                             rise > 0 ? "UP" : "down"))
            }
        }
    }
}

extension Contact {
    /// How much of each throw the hand was actually tracked through. A span
    /// whose middle is missing has its travel inferred across the gap rather
    /// than measured, and reads as a throw it may not have been.
    static func gaps(_ name: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw)
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let times = f.map(\.time)
        print("\n── \(name): how much of each throw was tracked ──")
        for hand in [JointID.leftWrist, JointID.rightWrist] {
            for s in ReachEngine.settles(of: hand, in: f, torso: torso) {
                let n = s.to - s.from + 1
                let seen = (s.from...s.to).filter { f[$0].pt(hand) != nil }.count
                // The longest unbroken run of missing frames inside the span.
                var worst = 0, run = 0
                for k in s.from...s.to {
                    if f[k].pt(hand) == nil { run += 1; worst = max(worst, run) } else { run = 0 }
                }
                print(String(format: "  %@ %5.2f -> %5.2f  tracked %3d/%3d (%3.0f%%)  longest gap %d frames",
                             hand == .leftWrist ? "left " : "right",
                             times[s.from], times[s.to], seen, n,
                             100 * Double(seen) / Double(n), worst))
            }
        }
    }
}

extension Contact {
    /// Travel per settle, against the bar a reach is compared to.
    static func travels(_ name: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { return }
        let times = f.map(\.time)
        print("\n── \(name): travel per settle (comparableTravel \(ReachEngine.comparableTravel)) ──")
        for hand in [JointID.leftWrist, JointID.rightWrist] {
            for s in ReachEngine.settles(of: hand, in: f, torso: torso) {
                guard let a = f[s.from].pt(hand), let b = f[s.to].pt(hand) else { continue }
                let sh: JointID = hand == .leftWrist ? .leftShoulder : .rightShoulder
                print(String(format: "  %@ %5.2f -> %5.2f  travelled %.2f torsos  shoulder %@/%@",
                             hand == .leftWrist ? "left " : "right",
                             times[s.from], times[s.to],
                             MetricsEngine.distance(a, b) / torso,
                             f[s.from].pt(sh) != nil ? "y" : "n",
                             f[s.to].pt(sh) != nil ? "y" : "n"))
            }
        }
    }
}
