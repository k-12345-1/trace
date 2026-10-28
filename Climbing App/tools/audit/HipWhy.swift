import Foundation
import CoreGraphics

/// Why the hip cue says nothing, per clip.
///
/// HipCheck prints the reading. A reading of exactly 0.000 has three quite
/// different causes and they call for different things: no rest in the climb
/// at all, a rest that fell just under the 0.8s bar, or a rest the planted-foot
/// test could not measure. Only the first is "these clips cannot exercise the
/// cue"; the other two would be ours to fix. So this separates them.
enum HipWhy {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip        torso  stillBar  pauses  pauseSec  longRun  inPause  usable  reading  gate")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            // The same frames compute() measures: the ascent, confident, with
            // a centre of mass. Reading raw frames here said "no com path" on
            // six clips and that was the probe being wrong, not the engine.
            let tracked = MetricsEngine.ascent(raw)
                .filter { $0.meanConfidence > 0 && $0.com != nil }
            let path = tracked.compactMap { $0.com }
            let times = tracked.map(\.time)
            let torso = MetricsEngine.medianTorso(tracked) ?? 0.2
            let bar = MetricsEngine.stillSpeed(torso: torso)
            let rests = MetricsEngine.pauses(path: path, times: times, torso: torso)
            let pauseSec = rests.reduce(0.0) { $0 + ($1.end - $1.start) }

            // The longest unbroken run under the bar, whether or not it became
            // a pause: the near-miss, which says whether 0.8s is the gate.
            let speeds = MetricsEngine.windowedSpeed(path: path, times: times,
                                                     half: MetricsEngine.stillWindow)
            var longest = 0.0, start: Double? = nil
            for (i, s) in speeds.enumerated() {
                let t = i < times.count ? times[i] : 0
                if s < bar {
                    if start == nil { start = t }
                    longest = max(longest, t - (start ?? t))
                } else { start = nil }
            }

            let offsets = MetricsEngine.lateralOffsets(frames: tracked)
            var inPause = 0, usable = 0
            for (i, f) in tracked.enumerated()
            where rests.contains(where: { f.time >= $0.start && f.time <= $0.end }) {
                inPause += 1
                if i < offsets.count, offsets[i] != nil { usable += 1 }
            }
            let reading = MetricsEngine.comOffsetFromFeet(frames: tracked, times: times)
            let gate = rests.isEmpty
                ? (longest >= 0.6 ? "no rest (longest run \(String(format: "%.2f", longest))s, bar 0.80)"
                                  : "no rest, and not close")
                : (usable < MetricsEngine.minimumStillSamples
                   ? "rest found, feet not planted in it"
                   : "measured")
            print(String(format: "%-10@  %.3f  %.5f  %5d  %7.2f  %7.2f  %7d %7d  %7.3f  %@",
                         name, torso, bar, rests.count, pauseSec, longest,
                         inPause, usable, reading, gate))
        }
    }
}
