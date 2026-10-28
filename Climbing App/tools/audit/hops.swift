import Foundation
import CoreGraphics

/// Every foot move between two settled placements, across every clip, with
/// how far it went. `footAdjustDistance` decides which of these are called
/// repositioning and which are called going to a new hold, and unlike the
/// constant beside it that line carries no measurement.
enum Hops {
    struct H { let clip: String; let ankle: String; let at: Double
               let moved: Double; let gap: Double }

    static func all(_ names: [String]) -> [H] {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var out: [H] = []
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let frames = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(frames), torso > 0.01 else { continue }
            for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
                let ps = MetricsEngine.placements(of: ankle, in: frames, torso: torso)
                guard ps.count > 1 else { continue }
                for k in 1..<ps.count {
                    let from = ps[k-1], to = ps[k]
                    let moved = hypot(to.at.x - from.at.x, to.at.y - from.at.y) / torso
                    let gap = to.start - from.end
                    guard gap < MetricsEngine.footAdjustSeconds,
                          moved >= MetricsEngine.footAdjustLeast else { continue }
                    out.append(H(clip: name, ankle: ankle == .leftAnkle ? "L" : "R",
                                 at: to.start, moved: moved, gap: gap))
                }
            }
        }
        return out.sorted { $0.moved < $1.moved }
    }

    /// Which of those moves survive the anchor merge and are actually
    /// counted, because only those reach a climber.
    static func counted(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let hs = all(names)
        print("\n── the moves that are actually counted ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let frames = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            let times = MetricsEngine.footAdjustmentTimes(frames: frames)
            print("  \(name): \(times.count) counted")
            for t in times {
                let m = hs.filter { $0.clip == name && abs($0.at - t) < 0.01 }
                print(String(format: "      %.2fs  %@", t,
                             m.isEmpty ? "no matching move" :
                             m.map { String(format: "%@ %.2f torsos", $0.ankle, $0.moved) }
                                 .joined(separator: ", ")))
            }
        }
    }

    static func run(_ names: [String]) {
        let hs = all(names)
        print("\n── every foot move between settled placements, by distance ──")
        print("   (the bar between a reposition and a new hold is \(MetricsEngine.footAdjustDistance))")
        for h in hs {
            print(String(format: "  %-11@ %@ %6.2fs  %.2f torsos, gap %.2fs   %@",
                         h.clip, h.ankle, h.at, h.moved, h.gap,
                         h.moved < MetricsEngine.footAdjustDistance ? "REPOSITION" : "new hold"))
        }
        print("  \(hs.count) moves; \(hs.filter { $0.moved < MetricsEngine.footAdjustDistance }.count) called repositioning")
    }
}
