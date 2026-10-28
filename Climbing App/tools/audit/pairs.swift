import Foundation
import CoreGraphics

/// Repositionings and steps are the same placement pairs split at nine tenths
/// of a torso length. The comment in TechniqueEngine says both use the same
/// plant test; they do not, so the two halves are not halves of one thing.
enum Pairs {
    static func run(_ name: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let f = MetricsEngine.ascent(frames)
        guard let torso = MetricsEngine.medianTorso(f) else { return }
        print("\n\(name): consecutive settled placements, in torso lengths")

        for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
            // The foot-precision engine's own plant test.
            let series: [(t: Double, p: CGPoint)] = f.compactMap {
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
            var places: [(start: Double, end: Double, at: CGPoint)] = []
            func bank(_ a: Int, _ b: Int) {
                guard b >= a, series[b].t - series[a].t >= MetricsEngine.footSettleSeconds else { return }
                places.append((series[a].t, series[b].t, series[(a + b) / 2].p))
            }
            var run: Int?
            for i in series.indices {
                if planted[i] { if run == nil { run = i } } else if let s = run { bank(s, i - 1); run = nil }
            }
            if let s = run { bank(s, series.count - 1) }

            // The technique engine's plant test, on the same frames.
            let other = MetricsEngine.plantedFeet(frames: f)
            let onShare = Double(other.filter { $0.contains(ankle) }.count) / Double(max(1, other.count))

            print(String(format: "  %@: %d placements by the precision test, planted in %.0f%% of frames by the technique test",
                         ankle == .leftAnkle ? "left " : "right", places.count, onShare * 100))
            guard places.count > 1 else { continue }
            var line = "      gaps: "
            for k in 1..<places.count {
                let a = places[k - 1], b = places[k]
                let moved = hypot(a.at.x - b.at.x, a.at.y - b.at.y) / torso
                let tag = moved < MetricsEngine.footAdjustLeast ? "same spot"
                        : moved < MetricsEngine.footAdjustDistance ? "RESET" : "STEP"
                line += String(format: "%.2f(%@, gap %.1fs)  ", moved, tag, b.start - a.end)
            }
            print(line)
        }
    }
}
