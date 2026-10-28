import Foundation
import CoreGraphics

/// Two bars stand between a departure-and-return and being reported: how far
/// it got from the point it comes back to, and how far it travelled. Only one
/// of them has been measured. This walks every span the engine finds and says
/// which bar, if either, threw it out.
enum WhichBar {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── every span the walk finds, and what decided it ──")
        var byAmp = 0, byTravel = 0, byBoth = 0, kept = 0
        var ampOnly: [Double] = [], travelOnly: [Double] = []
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
            var i = 0
            while i < path.count - 1 {
                var reached = 0.0
                var end: Int?
                var j = i + 1
                while j < path.count, times[j] - times[i] <= WasteEngine.maximumSeconds {
                    let d = away(i, j)
                    reached = max(reached, d)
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
                let failsAmp = amp < WasteEngine.minimumAmplitude
                let failsTravel = travel < WasteEngine.minimumTravel
                if failsAmp && failsTravel { byBoth += 1 }
                else if failsAmp { byAmp += 1; ampOnly.append(travel) }
                else if failsTravel { byTravel += 1; travelOnly.append(amp) }
                else { kept += 1 }
                i = e
            }
        }
        print("  kept                          \(kept)")
        print("  thrown out by both bars       \(byBoth)")
        print(String(format: "  by the amplitude bar alone    %d  (these travelled %@)",
                     byAmp, ampOnly.sorted().map { String(format: "%.1f", $0) }.joined(separator: ", ")))
        print(String(format: "  by the travel bar alone       %d  (these reached %@)",
                     byTravel, travelOnly.sorted().map { String(format: "%.2f", $0) }.joined(separator: ", ")))
    }
}
