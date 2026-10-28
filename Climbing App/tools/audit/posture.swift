import Foundation
import CoreGraphics

/// Does the tracker do worse when the climber is balled up?
///
/// On katie0675 whole seconds track perfectly and whole seconds find nothing
/// at all while the picture stays equally sharp and the climber stays equally
/// visible. The frames that fail have no pose to measure, but the frames
/// around them do, so the question can be asked of the ones either side of a
/// gap against the ones in the middle of a good run.
enum Posture {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── how spread the body is, beside a gap and away from one ──")
        print("   spread is the bounding box of the joints, in torso lengths")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  let raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            let tracked = raw.filter { $0.meanConfidence > 0.01 }
            guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.01 else { continue }
            func spread(_ f: PoseFrame) -> Double? {
                var xs: [Double] = [], ys: [Double] = []
                for id in JointID.allCases {
                    guard let p = f.joints[id], p.isUsable else { continue }
                    xs.append(p.x); ys.append(p.y)
                }
                guard xs.count >= 8 else { return nil }
                return hypot(xs.max()! - xs.min()!, ys.max()! - ys.min()!) / torso
            }
            // A frame is "beside a gap" when the tracker loses the body within
            // a third of a second either side of it.
            var beside: [Double] = [], clear: [Double] = []
            for (i, f) in raw.enumerated() {
                guard f.meanConfidence > 0.01, let s = spread(f) else { continue }
                let lo = max(0, i - 20), hi = min(raw.count - 1, i + 20)
                let nearGap = raw[lo...hi].contains { $0.meanConfidence <= 0.01 }
                if nearGap { beside.append(s) } else { clear.append(s) }
            }
            func say(_ v: [Double]) -> String {
                guard !v.isEmpty else { return "none" }
                let s = v.sorted()
                return String(format: "%.2f (n=%d)", s[s.count / 2], v.count)
            }
            print(String(format: "  %-11@ beside a gap %@   well clear %@", name,
                         say(beside), say(clear)))
        }
    }
}
