import Foundation
import CoreGraphics

/// Did the body come back, or only the point being tracked?
///
/// Five excursions near the bar were judged by eye. Two read as real and two
/// as ambiguous, and in both ambiguous ones the centre of mass returns while
/// the body arrives in a different shape. This measures that directly: how
/// far the joints are from where they were, at the moment the centre says it
/// is back.
enum Shape {
    static let labelled: [(clip: String, start: Double, end: Double, amp: Double, verdict: String)] = [
        ("climb0514", 20.10, 22.65, 0.55, "real"),
        ("climb0514", 12.11, 13.33, 0.51, "ambiguous"),
        ("climb0514", 17.61, 21.30, 0.46, "real"),
        ("climb0514",  6.18,  8.31, 0.40, "ambiguous"),
        ("katie0676",  7.56,  9.20, 0.31, "not real"),
    ]

    static let joints: [JointID] = [.leftShoulder, .rightShoulder, .leftHip, .rightHip,
                                    .leftWrist, .rightWrist, .leftAnkle, .rightAnkle,
                                    .leftKnee, .rightKnee, .leftElbow, .rightElbow]

    static func run() {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        var cache: [String: ([PoseFrame], Double)] = [:]
        print("\n── did the body come back, or only the centre of mass? ──")
        print("  amp   verdict      joints back within   feet back within   hands back within")
        for l in labelled {
            if cache[l.clip] == nil {
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + l.clip + ".json")),
                      var fr = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
                fr = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                    PoseTracker.rejectingImpossibleMoves(fr)))
                let f = MetricsEngine.ascent(fr).filter { $0.com != nil }
                cache[l.clip] = (f, MetricsEngine.medianTorso(f) ?? 1)
            }
            guard let (f, torso) = cache[l.clip] else { continue }
            func at(_ t: Double) -> PoseFrame? {
                f.min { abs($0.time - t) < abs($1.time - t) }
            }
            guard let a = at(l.start), let b = at(l.end) else { continue }
            // Everything measured relative to the hips, so this is about the
            // shape the body is in and not about where it is on the wall.
            func rel(_ fr: PoseFrame, _ id: JointID) -> CGPoint? {
                guard let p = fr.pt(id), let lh = fr.pt(.leftHip), let rh = fr.pt(.rightHip)
                else { return nil }
                return CGPoint(x: p.x - (lh.x + rh.x) / 2, y: p.y - (lh.y + rh.y) / 2)
            }
            func spread(_ ids: [JointID]) -> Double {
                var ds: [Double] = []
                for id in ids {
                    guard let p = rel(a, id), let q = rel(b, id) else { continue }
                    ds.append(hypot(p.x - q.x, p.y - q.y) / torso)
                }
                return ds.isEmpty ? -1 : ds.reduce(0, +) / Double(ds.count)
            }
            print(String(format: "  %.2f  %-11@  %.2f                 %.2f               %.2f",
                         l.amp, l.verdict, spread(joints),
                         spread([.leftAnkle, .rightAnkle]), spread([.leftWrist, .rightWrist])))
        }
    }
}
