import Foundation
import CoreGraphics

/// The flare finding needs the elbow out for a whole second. The longest real
/// instance in this footage is 0.20s, which says the bar is not met but says
/// nothing about how much these climbers climb with an elbow out.
///
/// This counts every stretch that meets the geometry, so the shape of the
/// thing can be seen rather than only its maximum.
enum FlareSpan {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── every stretch with the elbow out, by length ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01,
                  let a = f.first?.time, let b = f.last?.time, b > a else { continue }
            var spans: [Double] = []
            var inFlare = 0.0, start: Double?
            for fr in f {
                var out = false
                for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                     (JointID.rightShoulder, JointID.rightElbow, JointID.rightWrist)] {
                    guard let s = fr.pt(sh), let e = fr.pt(el), let w = fr.pt(wr) else { continue }
                    let ang = MetricsEngine.angle(at: e, from: s, to: w)
                    guard ang >= MetricsEngine.plausibleElbow, ang < TechniqueEngine.flareBentBelow
                    else { continue }
                    if TechniqueEngine.elbowOffLine(shoulder: s, elbow: e, wrist: w) / torso
                        >= TechniqueEngine.flareAbove { out = true }
                }
                if out {
                    if start == nil { start = fr.time }
                } else if let st = start {
                    spans.append(fr.time - st); inFlare += fr.time - st; start = nil
                }
            }
            if let st = start, let last = f.last?.time { spans.append(last - st); inFlare += last - st }
            let sorted = spans.sorted(by: >)
            print(String(format: "  %-11@ %3d stretches, %.1f%% of the climb, longest %.2fs, top five %@",
                         name, spans.count, inFlare / (b - a) * 100, sorted.first ?? 0,
                         sorted.prefix(5).map { String(format: "%.2f", $0) }.joined(separator: " ")))
        }
        print(String(format: "   the finding wants one stretch of %.1fs and %.1fs in total",
                     TechniqueEngine.flareHeld, FindingEngine.flaredSeconds))
    }
}
