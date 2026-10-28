import Foundation
import CoreGraphics

/// Where the body actually is through the end of a clip, in torsos above the
/// lowest point, so "the top" can be located rather than assumed.
/// TAIL=clip:from:to
enum Tail {
    static func run(_ spec: String) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let p = spec.split(separator: ":")
        let name = String(p[0]), a = Double(p[1]) ?? 0, b = Double(p[2]) ?? 999
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let all = raw.filter { $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(all), torso > 0.01 else { return }
        let low = all.map { $0.com!.y }.max() ?? 0
        let kept = MetricsEngine.ascent(raw)
        print("\n── \(name): height above the lowest point, torsos ──")
        print(String(format: "   ascent kept %.2f-%.2fs of a clip ending %.2fs",
                     kept.first?.time ?? -1, kept.last?.time ?? -1, all.last?.time ?? -1))
        var best = -99.0, bestT = 0.0
        for f in all {
            let h = (low - f.com!.y) / torso
            if h > best { best = h; bestT = f.time }
        }
        print(String(format: "   highest at %.2fs, %.2f torsos up", bestT, best))
        for f in all where f.time >= a && f.time <= b {
            if Int((f.time * 100).rounded()) % 25 == 0 {
                print(String(format: "  %5.2f  %5.2f", f.time, (low - f.com!.y) / torso))
            }
        }
    }
}
