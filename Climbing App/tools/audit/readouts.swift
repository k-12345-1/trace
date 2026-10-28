import Foundation

/// Every number the results page puts on one screen, side by side, so pairs
/// that contradict each other can be seen. Two of today's defects were of
/// that kind and neither needed footage to find.
enum Readouts {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let m = MetricsEngine.compute(frames: raw)
            print("\n=== \(name)  trustworthy=\(m.isTrustworthy)")
            guard m.isTrustworthy else { continue }
            let climbing = MetricsEngine.ascent(raw)
            let f = FindingEngine.findings(from: m, frames: climbing)
            func s(_ l: String, _ v: String, _ u: String) {
                print(String(format: "   %-22@ %8@  %@", l, v, u))
            }
            s("Entropy", String(format: "%.2f", m.entropy), "nats")
            s("Smoothness", m.movingJerk.map { String(format: "%.1f", $0) } ?? "—",
              m.movingJerk == nil ? "too few moves" : "per move")
            s("Between moves", m.moveWaste.map { "\(Int(($0 * 100).rounded()))" } ?? "—",
              m.moveWaste == nil ? "too few moves" : "% off the line")
            s("Static elbow", "\(Int(m.staticElbowAngle.rounded()))", "degrees")
            s("Stops", "\(m.pauseCount)", m.pauseTotal > 0 ? "\(Int(m.pauseTotal.rounded()))s" : "—")
            s("Foot resets", "\(m.footAdjustments)", "")
            s("Weight outside feet", m.comOffsetFromFeet > 0
                ? String(format: "%.2f", m.comOffsetFromFeet) : "—",
              m.comOffsetFromFeet > 0 ? "hip widths resting"
                  : m.pauseCount > 0 ? "rest too faint to read" : "no rests")
            s("Deadpoint", m.hasDynamicMoves
                ? String(format: "%.1f", m.meanDeadpointError / 1000) : "—",
              m.hasDynamicMoves ? "s off" : "no dynos")
            s("In opposition", "\(Int((m.bracketedFraction * 100).rounded()))", "% of the time")
            s("Compression", m.compressionFraction > 0.01
                ? "\(Int((m.compressionFraction * 100).rounded()))" : "—",
              m.compressionFraction > 0.01 ? "% squeezing" : "none")
            for x in f { print("   FINDING  \(x.severity.label) · \(x.kind.title) · \(x.message)") }
        }
    }
}
