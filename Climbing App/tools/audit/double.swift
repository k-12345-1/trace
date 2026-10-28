import Foundation
import CoreGraphics

/// Two questions about the efficiency rating, asked of data rather than of the
/// code: does it charge one wasted move twice, and is "between moves" reading
/// detour or reading tracker noise?
enum Double_ {

    static func body(_ t: Double, _ x: Double, _ y: Double) -> PoseFrame {
        let j: [JointID: Joint] = [
            .leftShoulder: Joint(x: x - 0.03, y: y - 0.10, confidence: 0.9),
            .rightShoulder: Joint(x: x + 0.03, y: y - 0.10, confidence: 0.9),
            .leftElbow: Joint(x: x - 0.05, y: y - 0.18, confidence: 0.9),
            .rightElbow: Joint(x: x + 0.05, y: y - 0.18, confidence: 0.9),
            .leftWrist: Joint(x: x - 0.05, y: y - 0.26, confidence: 0.9),
            .rightWrist: Joint(x: x + 0.05, y: y - 0.26, confidence: 0.9),
            .leftHip: Joint(x: x - 0.03, y: y, confidence: 0.9),
            .rightHip: Joint(x: x + 0.03, y: y, confidence: 0.9),
            .leftKnee: Joint(x: x - 0.03, y: y + 0.10, confidence: 0.9),
            .rightKnee: Joint(x: x + 0.03, y: y + 0.10, confidence: 0.9),
            .leftAnkle: Joint(x: x - 0.03, y: y + 0.20, confidence: 0.9),
            .rightAnkle: Joint(x: x + 0.03, y: y + 0.20, confidence: 0.9)
        ]
        return PoseFrame(time: t, joints: j, com: CGPoint(x: x, y: y), meanConfidence: 0.9)
    }

    static func reading(_ name: String, _ pts: [(Double, Double)]) {
        let frames = pts.enumerated().map { body(Double($0.offset) / 30, $0.element.0, $0.element.1) }
        let m = MetricsEngine.compute(frames: frames)
        let c = Climb(recordedAt: Date(timeIntervalSince1970: 0), videoFilename: "x",
                      label: name, metrics: m, findings: [], frames: frames)
        guard let e = EfficiencyEngine.read(c) else { print("  \(name): not read"); return }
        print(String(format: "  %-26@ %@  cost %.3f", name, e.grade.label, e.cost))
        for p in e.components where p.contribution > 0.0005 {
            print(String(format: "      %-14@ %.2f x %.2f = %.3f  (%@)",
                         p.name, p.cost, p.weight, p.contribution, p.detail))
        }
    }

    /// One wasted excursion, the same length and duration, in two directions.
    static func sameWasteTwoDirections() {
        let step = 0.006           // a torso is about 0.30 here, so this is small
        var up: [(Double, Double)] = []
        var y = 0.84
        for _ in 0..<40 { up.append((0.50, y)); y -= step }          // climb
        for _ in 0..<25 { up.append((0.50, y)); y += step }          // drop back down
        for _ in 0..<25 { up.append((0.50, y)); y -= step }          // climb it again
        for _ in 0..<40 { up.append((0.50, y)); y -= step }          // carry on

        // The same path length and the same duration, but the excursion is
        // sideways: out and back, which gains nothing in exactly the same way.
        var across: [(Double, Double)] = []
        var (ax, ay) = (0.50, 0.84)
        for _ in 0..<40 { across.append((ax, ay)); ay -= step }
        for _ in 0..<25 { across.append((ax, ay)); ax += step }
        for _ in 0..<25 { across.append((ax, ay)); ax -= step }
        for _ in 0..<40 { across.append((ax, ay)); ay -= step }

        var clean: [(Double, Double)] = []
        var cy = 0.84
        for _ in 0..<130 { clean.append((0.50, cy)); cy -= step * 80 / 130 }

        print("\n── the same wasted movement, up and down versus out and back ──")
        reading("nothing wasted", clean)
        reading("wasted going up and down", up)
        reading("wasted going out and back", across)
    }

    /// Is "between moves" reading detour, or reading the tracker?
    ///
    /// The excess it reports is path length minus the straight line, summed per
    /// move. Path length is a sum of per-frame steps, so anything that jitters
    /// adds to it and never to the straight line. Walking the same move at a
    /// coarser stride cancels jitter and keeps real detour, so if the number
    /// collapses with stride it was never detour.
    static func jitter(_ name: String, _ frames: [PoseFrame]) {
        let tracked = MetricsEngine.ascent(frames).filter { $0.com != nil }
        guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.01,
              let moves = MoveEngine.read(frames: tracked) else { print("  \(name): no moves"); return }
        let path = tracked.map { $0.com! }
        let times = tracked.map(\.time)
        func index(_ t: Double) -> Int {
            times.indices.min { abs(times[$0] - t) < abs(times[$1] - t) } ?? 0
        }
        func hop(_ a: Int, _ b: Int) -> Double {
            (pow(path[b].x - path[a].x, 2) + pow(path[b].y - path[a].y, 2)).squareRoot()
        }
        func travelled(_ a: Int, _ b: Int, _ k: Int) -> Double {
            var d = 0.0, i = a
            while i + k <= b { d += hop(i, i + k); i += k }
            if i < b { d += hop(i, b) }
            return d
        }

        // The noise floor, read off the climb itself: the tenth percentile of
        // the per-frame step is what the body does when it is barely moving.
        var steps: [Double] = []
        for i in 1..<path.count { steps.append(hop(i - 1, i) / torso) }
        let sorted = steps.sorted()
        let floor = sorted[max(0, sorted.count / 10)]

        var line = String(format: "  %-11@ torso %.3f  noise floor %.4f torso/frame", name, torso, floor)
        var frameCount = 0
        for k in [1, 2, 3, 5] {
            var t = 0.0, d = 0.0
            for mv in moves.moves {
                let a = index(mv.start), b = index(mv.end)
                if k == 1 { frameCount += b - a }
                t += travelled(a, b, k)
                d += hop(a, b)
            }
            let waste = t > 1e-9 ? max(0, t - d) / t : 0
            line += String(format: "  @%d:%.0f%%", k, waste * 100)
        }
        // What a perfectly straight move would report, given this clip's own
        // noise floor and this many frames of it.
        let straightTravel = Double(frameCount) * floor * torso
        var realDirect = 0.0
        for mv in moves.moves { realDirect += mv.direct }
        let fake = straightTravel > 1e-9 ? min(1, straightTravel / (realDirect + straightTravel)) : 0
        line += String(format: "   noise alone would report %.0f%%", fake * 100)
        print(line)
    }

    static func run(_ clips: [String]) {
        sameWasteTwoDirections()
        print("\n── between moves: the same moves walked at a coarser stride ──")
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in clips {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            jitter(name, frames)
        }
    }
}
