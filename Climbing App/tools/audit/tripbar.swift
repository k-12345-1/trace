import Foundation
import CoreGraphics

/// WasteEngine.read with the amplitude bar as an argument, so what the bar
/// does to the reported excursions can be measured rather than reasoned
/// about. Everything else is copied from the engine unchanged.
enum TripBar {
    struct E { let start: Double; let end: Double; let travel: Double }

    static func read(_ frames: [PoseFrame], bar: Double) -> (ex: [E], share: Double)? {
        let usable = frames.filter { $0.com != nil }
        guard usable.count >= 8, let torso = MetricsEngine.medianTorso(usable), torso > 0.01
        else { return nil }
        let path = usable.map { $0.com! }, times = usable.map(\.time)
        var cum: [Double] = [0]
        for i in 1..<path.count {
            cum.append(cum[i-1] + hypot(path[i].x - path[i-1].x, path[i].y - path[i-1].y) / torso)
        }
        func away(_ a: Int, _ b: Int) -> Double {
            hypot(path[b].x - path[a].x, path[b].y - path[a].y) / torso
        }
        var out: [E] = []
        var i = 0
        while i < path.count - 1 {
            var reached = 0.0
            var end: Int?
            var j = i + 1
            while j < path.count, times[j] - times[i] <= WasteEngine.maximumSeconds {
                let d = away(i, j)
                reached = max(reached, d)
                if reached >= WasteEngine.returnRadius && d < WasteEngine.returnRadius { end = j; break }
                j += 1
            }
            guard let e = end else { i += 1; continue }
            let peak = (i...e).max { away($0, e) < away($1, e) } ?? i
            var start = i
            for s in i...peak where away(s, e) < WasteEngine.returnRadius { start = s }
            let travel = cum[e] - cum[start]
            if travel >= WasteEngine.minimumTravel && away(peak, e) >= bar {
                out.append(E(start: times[start], end: times[e], travel: travel))
            }
            i = e
        }
        let wasted = out.reduce(0) { $0 + $1.travel }
        return (out, (cum.last ?? 0) > 0 ? wasted / (cum.last ?? 1) : 0)
    }

    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── what the amplitude bar does to the reported excursions ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let climbing = MetricsEngine.ascent(frames)
            print("  \(name)")
            for bar in [0.30, 0.35, 0.40, 0.45, 0.50, 0.55, 0.60] {
                guard let r = read(climbing, bar: bar) else { continue }
                let windows = r.ex.map { String(format: "%.1f-%.1f", $0.start, $0.end) }
                    .joined(separator: " ")
                print(String(format: "    bar %.2f: %d, %.0f%%  %@", bar, r.ex.count,
                             r.share * 100, windows))
            }
        }
    }
}
