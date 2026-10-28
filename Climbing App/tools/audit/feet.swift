import Foundation
import CoreGraphics

/// Every foot move the engine saw, kept or discarded, with the numbers it
/// decided on, so the "imprecise feet" count can be checked rather than
/// trusted.
enum Feet {
    static func audit(_ frames: [PoseFrame]) {
        guard let torso = MetricsEngine.medianTorso(frames), torso > 0.01 else { return }
        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            let series: [(t: Double, p: CGPoint)] = frames.compactMap {
                guard let p = $0.pt(ankle) else { return nil }
                return (t: $0.time, p: p)
            }
            guard series.count > 4 else { continue }
            var planted = [Bool](repeating: false, count: series.count)
            var lo = 0, hi = 0
            for i in series.indices {
                while lo < i && series[i].t - series[lo].t > MetricsEngine.footPlantWindow { lo += 1 }
                while hi < series.count - 1 && series[hi + 1].t - series[i].t <= MetricsEngine.footPlantWindow { hi += 1 }
                var worst = 0.0
                for k in lo...hi { worst = max(worst, hypot(series[k].p.x - series[i].p.x, series[k].p.y - series[i].p.y)) }
                planted[i] = worst / torso <= MetricsEngine.footPlantRadius
            }
            var runs: [(start: Double, end: Double, at: CGPoint)] = []
            var runStart: Int?
            func close(_ from: Int, _ to: Int) {
                guard to >= from, series[to].t - series[from].t >= MetricsEngine.footSettleSeconds else { return }
                let m = (from + to) / 2
                runs.append((series[from].t, series[to].t, series[m].p))
            }
            for i in series.indices {
                if planted[i] { if runStart == nil { runStart = i } }
                else if let f = runStart { close(f, i - 1); runStart = nil }
            }
            if let f = runStart { close(f, series.count - 1) }
            guard runs.count > 1 else { continue }
            print("    \(ankle): \(runs.count) placements")
            for k in 1..<runs.count {
                let a = runs[k - 1], b = runs[k]
                let moved = hypot(a.at.x - b.at.x, a.at.y - b.at.y) / torso
                let gap = b.start - a.end
                let kept = moved < MetricsEngine.footAdjustDistance && gap < MetricsEngine.footAdjustSeconds
                print(String(format: "      %.2f -> %.2f  moved %.2f torsos, gap %.2fs  %@",
                             a.end, b.start, moved, gap, kept ? "COUNTED as a reposition" : "ignored (new hold or considered)"))
            }
        }
    }
}
