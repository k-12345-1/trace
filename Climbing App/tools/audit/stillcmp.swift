import Foundation
import CoreGraphics

/// Two definitions of "still" in one file, counted side by side.
///
/// `staticElbow` calls a frame still when its frame-to-frame speed is under
/// the bar. `pauses` calls a stretch still when its *windowed* speed is under
/// the same bar. The efficiency card prints one as "while still" and the
/// other as "not moving", a row apart.
enum StillCmp {
    static func run(_ names: [String]) {
        for name in names {
            let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let tracked = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard tracked.count > 2 else { print("\(name): too short"); continue }
            let times = tracked.map(\.time)
            let path = tracked.compactMap { $0.com }
            let dur = (times.last ?? 0) - (times.first ?? 0)

            let fast = MetricsEngine.speedSeries(path: path, times: times)
            let bar = MetricsEngine.stillSpeed(of: tracked)
            let perFrame = zip(fast, times.indices).filter { $0.0 < bar }.count
            // Seconds, at the clip's own frame spacing.
            let step = dur / Double(max(1, tracked.count - 1))
            let perFrameSecs = Double(perFrame) * step

            let torso = MetricsEngine.medianTorso(tracked) ?? 0
            let ps = MetricsEngine.pauses(path: path, times: times, torso: torso)
            let pauseSecs = ps.reduce(0) { $0 + ($1.end - $1.start) }

            let angle = MetricsEngine.staticElbow(frames: tracked, times: times)
            print(String(format:
                "%-10@ seen %.1fs | frame-still %.1fs (%.0f%%) | windowed-still %.1fs (%.0f%%) | elbow %.0f°",
                name, dur, perFrameSecs, perFrameSecs / dur * 100,
                pauseSecs, pauseSecs / dur * 100, angle))
        }
    }
}
