import Foundation
import CoreGraphics

/// Which frames each stillness test admits, and what the arm reads in them.
enum WhichFrames {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            let path = f.compactMap { $0.com }, times = f.map(\.time)
            let bar = MetricsEngine.stillSpeed(of: f)
            let lengths = MetricsEngine.limbLengths(f)
            let fast = MetricsEngine.speedSeries(path: path, times: times)
            let win = MetricsEngine.windowedSpeed(path: path, times: times,
                                                  half: MetricsEngine.stillWindow)
            var only_f: [Double] = [], only_w: [Double] = [], both: [Double] = []
            for i in f.indices {
                guard i < fast.count, i < win.count,
                      let a = MetricsEngine.holdingElbow(f[i], lengths: lengths) else { continue }
                let isF = fast[i] < bar, isW = win[i] < bar
                if isF && isW { both.append(a) } else if isF { only_f.append(a) }
                else if isW { only_w.append(a) }
            }
            func mean(_ v: [Double]) -> String {
                v.isEmpty ? "   -" : String(format: "%3.0f", v.reduce(0,+)/Double(v.count))
            }
            print(String(format: "%-10@  both %3d frames %@°  |  frame-only %3d %@°  |  window-only %3d %@°",
                         name, both.count, mean(both),
                         only_f.count, mean(only_f), only_w.count, mean(only_w)))
        }
    }
}
