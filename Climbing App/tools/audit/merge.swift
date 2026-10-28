import Foundation
import CoreGraphics

/// A foot that keeps fidgeting on one hold is one piece of fidgeting.
///
/// Every repositioning counted is real, checked against the footage. But six
/// of the eleven on katie0676 are the same foot shuffling on one volume inside
/// four seconds, and eleven faults is not what a coach watching would have
/// said. The question is what counts as one event.
///
/// The rule tested here uses a distance the app already has a meaning for
/// rather than a new number: `footAdjustDistance` is the hop that means the
/// foot went to a different hold, so while the foot keeps landing inside that
/// of where the episode began, it is still on the same hold and still the same
/// piece of fidgeting.
enum Merge {
    static func episodes(_ name: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let f = MetricsEngine.ascent(frames).filter { $0.meanConfidence > 0 && $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(f) else { return }

        var raw = 0, merged = 0
        var detail: [String] = []
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let places = MetricsEngine.placements(of: ankle, in: f, torso: torso)
            guard places.count > 1 else { continue }
            var events: [(t: Double, at: CGPoint)] = []
            for k in 1..<places.count {
                let a = places[k - 1], b = places[k]
                let moved = MetricsEngine.distance(a.at, b.at) / torso
                if moved >= MetricsEngine.footAdjustLeast && moved < MetricsEngine.footAdjustDistance
                    && b.start - a.end < MetricsEngine.footAdjustSeconds {
                    events.append((b.start, b.at))
                }
            }
            raw += events.count
            var anchor: CGPoint?
            var episodes = 0
            for e in events {
                if let a = anchor, MetricsEngine.distance(a, e.at) / torso < MetricsEngine.footAdjustDistance {
                    continue                      // still fidgeting on the same hold
                }
                episodes += 1
                anchor = e.at
            }
            merged += episodes
            if !events.isEmpty {
                detail.append(String(format: "%@ %d->%d", ankle == .leftAnkle ? "L" : "R",
                                     events.count, episodes))
            }
        }
        print(String(format: "  %-11@ %2d repositionings -> %2d pieces of fidgeting   %@",
                     name, raw, merged, detail.joined(separator: "  ")))
    }

    static func run(_ names: [String]) {
        print("\n── one hold, one piece of fidgeting ──")
        for n in names { episodes(n) }
    }
}
