import Foundation

/// The stillness test behind the bent-arms sentence, against the one behind
/// the number it sits next to.
///
/// `MetricsEngine.staticElbow` was changed to judge stillness over a window,
/// because a body mid-move dips under a frame-to-frame speed bar whenever the
/// series flattens, and the angle recorded for that frame is a mid-move angle.
/// The comment there says it read arms as ten degrees more bent than they were
/// on katie0674. `FindingEngine.worstStaticElbowWindow` and
/// `FindingEngine.staticElbowAngle(in:)`, which pick the stretch the climber
/// is sent to watch and the angle the sentence quotes, were left on the
/// frame-to-frame test. This prints both, per clip.
enum ElbowWin {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("clip         frame-to-frame window   angle    windowed window        angle    quoted")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let frames = MetricsEngine.ascent(raw)
            let usable = frames.filter { $0.com != nil }
            guard usable.count > 2 else { continue }
            let lengths = MetricsEngine.limbLengths(usable)
            let still = MetricsEngine.stillSpeed(of: usable)
            let times = usable.map(\.time)

            // The two speed series, keyed by frame time the way each caller does it.
            let f2f = MetricsEngine.speedSeries(path: usable.compactMap { $0.com }, times: times)
            let win = MetricsEngine.windowedSpeed(path: usable.compactMap { $0.com },
                                                  times: times, half: MetricsEngine.stillWindow)
            guard f2f.count == usable.count, win.count == usable.count else { continue }

            func window(_ speeds: [Double]) -> FindingEngine.Window? {
                var at: [Double: Double] = [:]
                for (i, f) in usable.enumerated() { at[f.time] = speeds[i] }
                return FindingEngine.bestWindow(frames: usable) { f in
                    guard let s = at[f.time], s < still,
                          let holding = MetricsEngine.holdingElbow(f, lengths: lengths) else { return nil }
                    return 180 - holding
                }
            }
            func mean(_ speeds: [Double], _ w: FindingEngine.Window?) -> Double? {
                guard let w else { return nil }
                var a: [Double] = []
                for (i, f) in usable.enumerated() where f.time >= w.start && f.time <= w.end {
                    guard speeds[i] < still,
                          let holding = MetricsEngine.holdingElbow(f, lengths: lengths) else { continue }
                    a.append(holding)
                }
                return a.isEmpty ? nil : a.reduce(0, +) / Double(a.count)
            }
            let wa = window(f2f), wb = window(win)
            let aa = mean(f2f, wa), ab = mean(win, wb)
            func show(_ w: FindingEngine.Window?) -> String {
                guard let w else { return "      none      " }
                return String(format: "%6.2f-%-6.2f", w.start, w.end)
            }
            func deg(_ v: Double?) -> String { v.map { String(format: "%5.0f", $0) } ?? "    —" }
            print(String(format: "%-11@  %@  %@   %@  %@   %@",
                         name, show(wa), deg(aa), show(wb), deg(ab),
                         (aa != nil && ab != nil) ? String(format: "%+.0f deg", ab! - aa!) : ""))
        }
    }
}
