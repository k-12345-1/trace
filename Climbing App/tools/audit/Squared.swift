import Foundation
import CoreGraphics

/// What the climber is told, against what the picture shows.
///
/// Joint coordinates are Vision's, normalised to the frame: x is a share of
/// the width and y a share of the height. Every angle in Trace is then taken
/// on those numbers directly. On a frame that is not square that is not the
/// angle in the picture, because one axis is stretched against the other.
/// All six fixture clips are 2160x3840 once their rotation is applied, so x
/// is compressed by 2160/3840 against y, and a bent elbow reads straighter
/// or more bent than it looks depending on which way the arm points.
///
/// Checked against the frames: on katie0674 at 7.56s the right elbow reads
/// 85 degrees and measures 114 in the picture, with the skeleton sitting on
/// her arm.
///
/// This runs each clip twice, once as the app has it and once with x put in
/// the same units as y, and prints the readings a climber sees.
enum Squared {
    static func squared(_ frames: [PoseFrame], by k: Double) -> [PoseFrame] {
        frames.map { f in
            var out = f
            out.joints = f.joints.mapValues { j in
                var n = j; n.x = j.x * k; return n
            }
            if let c = f.com { out.com = CGPoint(x: Double(c.x) * k, y: Double(c.y)) }
            return out
        }
    }

    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        // The clips are 2160 wide by 3840 tall once rotated. K=0.5625 puts x
        // and y in one unit. K=0.3164, which is that squared, is what the same
        // climbing would have produced had the phone been held sideways: the
        // normalising frame swaps, so the warp lands the other way and doubles.
        let k = ProcessInfo.processInfo.environment["K"].flatMap(Double.init) ?? (2160.0 / 3840.0)
        let label2 = ProcessInfo.processInfo.environment["K"] != nil
            ? "the same climb filmed sideways" : "x and y in one unit"
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            print("\n=== \(name)")
            for (label, frames) in [("as shipped", raw), (label2, squared(raw, by: k))] {
                let m = MetricsEngine.compute(frames: frames)
                guard m.isTrustworthy else { print("  \(label): not trustworthy"); continue }
                let climbing = MetricsEngine.ascent(frames)
                let f = FindingEngine.findings(from: m, frames: climbing)
                let s = StrengthEngine.strengths(from: m)
                print(String(format: "  %-20@ static elbow %5.1f deg over %.2fs",
                             label, m.staticElbowAngle,
                             MetricsEngine.staticElbowSeconds(frames: frames)))
                for x in f { print("      finding   \(x.severity) · \(x.message)") }
                for x in s { print("      strength  \(x.kind) · \(x.detail)") }
            }
        }
    }
}
