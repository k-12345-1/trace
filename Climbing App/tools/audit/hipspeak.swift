import Foundation
import CoreGraphics

/// "Weight hanging off your arms" is the one finding that fires on no clip
/// whose footage exists. Its measurement does exist on two of them, below the
/// bar, so the geometry can be checked even though the sentence never appears.
enum HipSpeak {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── hips against feet, while actually resting ──")
        print("   the finding speaks above 0.74 hip widths")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 && $0.com != nil }
            let path = tracked.compactMap { $0.com }
            let torso = MetricsEngine.medianTorso(tracked) ?? 0.2
            let rests = MetricsEngine.pauses(path: path, times: tracked.map(\.time), torso: torso)
            // How many of the resting frames can actually be measured, which
            // is the difference between hips over feet and no reading at all.
            let offsets = MetricsEngine.lateralOffsets(frames: tracked)
            var usable = 0, inRest = 0
            for (i, f) in tracked.enumerated() {
                guard rests.contains(where: { f.time >= $0.start && f.time <= $0.end })
                else { continue }
                inRest += 1
                if i < offsets.count, offsets[i] != nil { usable += 1 }
            }
            print(String(format: "      %d of %d resting frames measurable (needs %d)",
                         usable, inRest, MetricsEngine.minimumStillSamples))
            print(String(format: "  %-11@ offset %.2f  from %d rest(s): %@", name,
                         m.comOffsetFromFeet, rests.count,
                         rests.map { String(format: "%.2f-%.2fs", $0.start, $0.end) }
                             .joined(separator: ", ")))
        }
    }
}
