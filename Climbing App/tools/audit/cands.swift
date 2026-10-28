import Foundation
import CoreGraphics

/// Every departure-and-return near the line, across every clip, so the bar can
/// be set against a set of judged events rather than against one.
enum Cands {
    struct C { let clip: String; let start: Double; let peak: Double; let end: Double
               let amp: Double; let travel: Double }

    static func all(_ names: [String], low: Double, high: Double) -> [C] {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var out: [C] = []
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let usable = MetricsEngine.ascent(frames).filter { $0.com != nil }
            guard usable.count >= 8, let torso = MetricsEngine.medianTorso(usable), torso > 0.01
            else { continue }
            let path = usable.map { $0.com! }, times = usable.map(\.time)
            var cum: [Double] = [0]
            for i in 1..<path.count {
                cum.append(cum[i-1] + hypot(path[i].x - path[i-1].x, path[i].y - path[i-1].y) / torso)
            }
            func away(_ a: Int, _ b: Int) -> Double {
                hypot(path[b].x - path[a].x, path[b].y - path[a].y) / torso
            }
            // The engine's walk, but with the amplitude bar dropped to `low`
            // so the near misses come out too.
            var i = 0
            while i < path.count - 1 {
                var reached = 0.0
                var end: Int?
                var j = i + 1
                while j < path.count, times[j] - times[i] <= WasteEngine.maximumSeconds {
                    let d = away(i, j)
                    reached = max(reached, d)
                    // The engine's own departure test, which is returnRadius
                    // and not the bar. Enumerating with the bar in here is
                    // what the engine used to do and it is why the candidate
                    // set moved every time the bar moved.
                    if reached >= WasteEngine.returnRadius && d < WasteEngine.returnRadius {
                        end = j; break
                    }
                    j += 1
                }
                guard let e = end else { i += 1; continue }
                let peak = (i...e).max { away($0, e) < away($1, e) } ?? i
                var start = i
                for t in i...peak where away(t, e) < WasteEngine.returnRadius { start = t }
                let travel = cum[e] - cum[start]
                let amp = away(peak, e)
                if travel >= WasteEngine.minimumTravel, amp >= low, amp <= high {
                    out.append(C(clip: name, start: times[start], peak: times[peak],
                                 end: times[e], amp: amp, travel: travel))
                }
                i = e   // consume either way, as the engine now does
            }
        }
        return out.sorted { $0.amp > $1.amp }
    }

    static func run(_ names: [String]) {
        let cs = all(names, low: 0.30, high: 0.75)
        print("\n── every departure and return between 0.30 and 0.75 torsos ──")
        for c in cs {
            print(String(format: "  %-11@ %6.2f -> %6.2f -> %6.2fs   amp %.2f  travelled %.2f   %@",
                         c.clip, c.start, c.peak, c.end, c.amp, c.travel,
                         c.amp >= WasteEngine.minimumAmplitude ? "REPORTED" : "not reported"))
        }
        print("  \(cs.count) candidates; bar is \(WasteEngine.minimumAmplitude)")
    }
}
