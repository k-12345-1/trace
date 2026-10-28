import Foundation

/// Every pause the engine finds, with how much of it was actually tracked.
///
/// `pauses()` walks the frames that survived filtering, so a stretch the
/// tracker dropped is not a hole in the series: it is two samples with a long
/// time between them, and the body "barely moved" because nothing looked.
enum GapRest {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let tracked = MetricsEngine.ascent(raw)
                .filter { $0.meanConfidence > 0 && $0.com != nil }
            let path = tracked.compactMap { $0.com }
            let times = tracked.map(\.time)
            let torso = MetricsEngine.medianTorso(tracked) ?? 0.2
            for p in MetricsEngine.pauses(path: path, times: times, torso: torso) {
                let kept = tracked.filter { $0.time >= p.start && $0.time <= p.end }.count
                let shot = raw.filter { $0.time >= p.start && $0.time <= p.end }.count
                let biggest = zip(times, times.dropFirst())
                    .filter { $0.0 >= p.start && $0.1 <= p.end }
                    .map { $0.1 - $0.0 }.max() ?? 0
                print(String(format: "%@  rest %.2f-%.2fs (%.2fs)  frames shot %d, kept %d (%.0f%%), biggest hole %.2fs",
                             name, p.start, p.end, p.end - p.start, shot, kept,
                             100.0 * Double(kept) / Double(max(shot, 1)), biggest))
            }
        }
    }
}
