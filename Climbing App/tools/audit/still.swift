import Foundation
import CoreGraphics

/// Is the stillness threshold above or below the tracker's own noise?
///
/// Pauses are found by differencing the centre of mass frame to frame and
/// calling it still below 0.175 torso lengths a second. If the tracker's own
/// jitter is faster than that, a motionless climber never reads as still and
/// the pause is never found.
enum Still {
    static func run(_ clips: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── the stillness threshold against the noise floor ──")
        for name in clips {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let tracked = MetricsEngine.ascent(frames).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.01 else { continue }
            let path = tracked.map { $0.com! }
            let times = tracked.map(\.time)
            let speeds = MetricsEngine.speedSeries(path: path, times: times)
            let still = MetricsEngine.stillSpeed(torso: torso)

            // The same speed, but over a window rather than frame to frame.
            func windowed(_ half: Double) -> [Double] {
                times.indices.map { i in
                    var a = i, b = i
                    while a > 0, times[i] - times[a] < half { a -= 1 }
                    while b < times.count - 1, times[b] - times[i] < half { b += 1 }
                    let dt = max(times[b] - times[a], 0.0005)
                    return (pow(path[b].x - path[a].x, 2) + pow(path[b].y - path[a].y, 2)).squareRoot() / dt
                }
            }
            let w = windowed(0.15)
            let sortedRaw = speeds.sorted(), sortedW = w.sorted()
            func pct(_ a: [Double], _ p: Int) -> Double { a[max(0, min(a.count - 1, a.count * p / 100))] }

            func stillShare(_ s: [Double]) -> Double {
                Double(s.filter { $0 < still }.count) / Double(max(1, s.count))
            }
            print(String(format: "  %-11@ still<%.4f/s | frame-to-frame 10th %.4f median %.4f, %.0f%% below | windowed 10th %.4f median %.4f, %.0f%% below",
                         name, still,
                         pct(sortedRaw, 10), pct(sortedRaw, 50), stillShare(speeds) * 100,
                         pct(sortedW, 10), pct(sortedW, 50), stillShare(w) * 100))

            // What the shipping detector actually does with this clip.
            let trackedC = MetricsEngine.ascent(frames).filter { $0.meanConfidence > 0 && $0.com != nil }
            let p2 = trackedC.compactMap { $0.com }, t2 = trackedC.map(\.time)
            let torso2 = MetricsEngine.medianTorso(trackedC) ?? 0.2
            let real = MetricsEngine.pauses(path: p2, times: t2, torso: torso2)
            print(String(format: "      shipping: torso %.4f still<%.4f, %d pause(s): %@",
                         torso2, MetricsEngine.stillSpeed(torso: torso2), real.count,
                         real.map { String(format: "%.2f-%.2fs", $0.start, $0.end) }.joined(separator: ", ")))
            let w2 = MetricsEngine.windowedSpeed(path: p2, times: t2, half: MetricsEngine.stillWindow)
            let below = w2.filter { $0 < MetricsEngine.stillSpeed(torso: torso2) }.count
            print(String(format: "      shipping: %d of %d frames below the line (%.0f%%)",
                         below, w2.count, Double(below) / Double(max(1, w2.count)) * 100))
            // Every still frame between 5.5 and 7.5s, for the clip we looked at.
            if name == "katie0674" {
                let line = MetricsEngine.stillSpeed(torso: torso2)
                let marks = t2.indices.filter { t2[$0] >= 5.5 && t2[$0] <= 7.6 }
                    .map { String(format: "%.2f:%@", t2[$0], w2[$0] < line ? "." : "X") }
                print("      5.5-7.6s  " + marks.joined(separator: " "))
            }

            // Run structure: how long the still stretches actually are, and
            // how much longer they get if a single frame over the line does
            // not end them. That is the difference between "she was moving"
            // and "the tracker twitched".
            func runs(_ sp: [Double], tolerate gap: Int) -> [(Double, Double)] {
                var out: [(Double, Double)] = []
                var start: Int?
                var over = 0
                for i in sp.indices {
                    if sp[i] < still {
                        if start == nil { start = i }
                        over = 0
                    } else if start != nil {
                        over += 1
                        if over > gap {
                            let e = i - over
                            if let s0 = start, times[e] - times[s0] >= 0.8 { out.append((times[s0], times[e])) }
                            start = nil; over = 0
                        }
                    }
                }
                if let s0 = start, let e = sp.indices.last, times[e] - times[s0] >= 0.8 { out.append((times[s0], times[e])) }
                return out
            }
            for gap in [0, 2, 4] {
                let r = runs(w, tolerate: gap)
                let total = r.reduce(0.0) { $0 + ($1.1 - $1.0) }
                print(String(format: "      allowing %d frame(s) over the line: %d pause(s), %.1fs, %.0f%% of the climb%@",
                             gap, r.count, total, total / max(0.001, times.last! - times.first!) * 100,
                             r.isEmpty ? "" : "  first at " + String(format: "%.2f-%.2fs", r[0].0, r[0].1)))
            }

            // The quietest second and a half, by the windowed speed, which is
            // the stretch to go and look at.
            let span = Int(1.5 / max(0.001, (times.last! - times.first!) / Double(times.count)))
            var best = 0, bestSum = Double.infinity
            if w.count > span, span > 1 {
                for i in 0...(w.count - span) {
                    let s = w[i..<(i + span)].reduce(0, +)
                    if s < bestSum { bestSum = s; best = i }
                }
                print(String(format: "      quietest 1.5s at %.2f-%.2fs, mean speed %.4f/s (%.2f x the threshold)",
                             times[best], times[best + span - 1], bestSum / Double(span),
                             bestSum / Double(span) / still))
            }
        }
    }
}
