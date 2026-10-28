import Foundation
import CoreGraphics

/// Round trips fire on one clip out of six. Silence is only worth anything if
/// you know what produced it, so this walks the same search WasteEngine walks
/// and reports the best candidate on every clip and the clause that rejected
/// it.
enum Trips2 {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── how close does each clip come to a round trip? ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let climbing = MetricsEngine.ascent(frames)
            let usable = climbing.filter { $0.com != nil }
            guard usable.count >= 8, let torso = MetricsEngine.medianTorso(usable), torso > 0.01
            else { print("  \(name): not readable"); continue }
            let path = usable.map { $0.com! }, times = usable.map(\.time)
            var cum: [Double] = [0]
            for i in 1..<path.count {
                cum.append(cum[i-1] + hypot(path[i].x - path[i-1].x, path[i].y - path[i-1].y) / torso)
            }
            func away(_ a: Int, _ b: Int) -> Double {
                hypot(path[b].x - path[a].x, path[b].y - path[a].y) / torso
            }

            // The same walk WasteEngine does, so the numbers mean what its
            // numbers mean: leave a point, get far enough from it, come back
            // inside the return radius.
            var bestAmp = 0.0, bestTravel = 0.0, bestAt = 0.0, returned = 0, qualified = 0
            var bestPeak = 0.0, bestEnd = 0.0
            var peakWander = 0.0           // furthest from any start, returned or not
            var i = 0
            while i < path.count - 1 {
                var reached = 0.0
                var end: Int?
                var j = i + 1
                while j < path.count, times[j] - times[i] <= WasteEngine.maximumSeconds {
                    let d = away(i, j)
                    reached = max(reached, d)
                    peakWander = max(peakWander, d)
                    if reached >= WasteEngine.minimumAmplitude && d < WasteEngine.returnRadius {
                        end = j; break
                    }
                    j += 1
                }
                guard let e = end else { i += 1; continue }
                returned += 1
                // The trim WasteEngine does: the excursion starts at the last
                // moment it was still where it comes back to, and the
                // amplitude is measured from the furthest point to that
                // return, not from wherever the walk began.
                let peak = (i...e).max { away($0, e) < away($1, e) } ?? i
                var start = i
                for t in i...peak where away(t, e) < WasteEngine.returnRadius { start = t }
                let travel = cum[e] - cum[start]
                let amp = away(peak, e)
                if travel > bestTravel {
                    bestAmp = amp; bestTravel = travel; bestAt = times[start]
                    bestPeak = times[peak]; bestEnd = times[e]
                }
                if travel >= WasteEngine.minimumTravel && amp >= WasteEngine.minimumAmplitude {
                    qualified += 1
                }
                i = e
            }
            let why: String
            if returned == 0 {
                why = String(format: "no departure of %.2f torsos ever came back; furthest it wandered was %.2f",
                             WasteEngine.minimumAmplitude, peakWander)
            } else if qualified == 0 && bestTravel < WasteEngine.minimumTravel {
                why = String(format: "came back, but once trimmed it had travelled only %.2f (needs %.2f)",
                             bestTravel, WasteEngine.minimumTravel)
            } else if qualified == 0 {
                why = String(format: "came back and travelled far enough, but only got %.2f from the return (needs %.2f)",
                             bestAmp, WasteEngine.minimumAmplitude)
            } else {
                why = "\(qualified) qualify"
            }
            let found = WasteEngine.read(frames: climbing)
            print(String(format: "  %-11@ %d returns; best %.2f torsos out, %.2f travelled, at %.1fs -> %@;  reported %d trip(s), %.0f%% of travel",
                         name, returned, bestAmp, bestTravel, bestAt, why,
                         found?.excursions.count ?? 0, (found?.share ?? 0) * 100))
            if bestTravel > 0 {
                print(String(format: "      best candidate: left %.2fs, furthest %.2fs, back %.2fs",
                             bestAt, bestPeak, bestEnd))
            }
        }
    }
}
