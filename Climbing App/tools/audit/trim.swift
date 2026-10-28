import Foundation
import CoreGraphics

/// The trim keeps the clip up to the *first* moment the body comes near its
/// high point. The reason given is that topping out and walking away are not
/// climbing, which is about what happens after the climb ends. Cutting at the
/// *last* such moment would say the same thing about the end of a clip and
/// stop cutting the middle of an attempt out.
///
/// Whether that is a change at all on real footage is measurable.
enum Trim {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── where the trim cuts, first approach to the peak against last ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var fr = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            fr = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(fr)))
            let usable = fr.filter { $0.com != nil }
            guard usable.count >= 4, let torso = MetricsEngine.medianTorso(usable), torso > 0.01
            else { continue }
            let heights = usable.map { $0.com!.y }.sorted()
            let peak = heights[min(heights.count - 1,
                                   Int(Double(heights.count) * MetricsEngine.topPercentile))]
            let after = MetricsEngine.afterLeavingTheGround(fr, torso: torso)
            var firstIdx: Int?, lastIdx: Int?
            for (i, f) in after.enumerated() {
                guard let com = f.com else { continue }
                if (com.y - peak) / torso <= MetricsEngine.ascentTop {
                    if firstIdx == nil { firstIdx = i }
                    lastIdx = i
                }
            }
            guard let f0 = firstIdx, let l0 = lastIdx else { print("  \(name): never near its peak"); continue }
            // How far below the peak the body goes between the first time it
            // is near the top and the last. Milling about at the top stays
            // high; coming down mid-attempt does not.
            var deepest = 0.0
            for i in f0...l0 {
                guard let com = after[i].com else { continue }
                deepest = max(deepest, (com.y - peak) / torso)
            }
            print(String(format: "  %-11@ first near peak %.1fs, last %.1fs, %3d frames between; deepest dip in between %.2f torsos",
                         name, after[f0].time, after[l0].time, l0 - f0, deepest))
        }
    }
}
