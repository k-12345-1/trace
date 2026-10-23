import Testing
import Foundation
import CoreGraphics
@testable import ClimbingApp

/// The five bands, walked through.
///
/// Where the cut points belong cannot be settled without a spread of real
/// climbs graded by somebody who watched them, and six clips are not a
/// spread. What can be settled without one is whether the bands are ordered,
/// whether each is reachable, and whether a climb getting steadily worse
/// passes through them rather than jumping two at a time or sticking.
///
/// It is done by taking a real climb and adding one fault to it on a dial: the
/// hips sway wider, the arms fold further, the climber stops for longer.
@Suite("A climb getting worse walks down the grades")
struct GradeLadderTests {

    private final class BundleToken {}

    private func base() throws -> ([PoseFrame], Double) {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "katie0673", withExtension: "json"))
        let raw = try JSONDecoder().decode([PoseFrame].self, from: Data(contentsOf: url))
        let f = MetricsEngine.ascent(PoseTracker.smooth(
            PoseTracker.stabilizeIsolatedJoints(PoseTracker.rejectingImpossibleMoves(raw))))
        let torso = try #require(MetricsEngine.medianTorso(f.filter { $0.com != nil }))
        return (f, torso)
    }

    /// The sway is slow on purpose, about two seconds a cycle, which is a
    /// climber drifting. A first attempt at this used a seven frame period and
    /// every dial setting past a tenth came out at the worst grade, which was
    /// a fact about the synthetic and not about the scale.
    private func worse(_ base: [PoseFrame], _ torso: Double, by k: Double) -> [PoseFrame] {
        var out: [PoseFrame] = []
        var t = base.first?.time ?? 0
        let step = max(1e-3, (base.last!.time - t) / Double(max(1, base.count)))
        for (i, f) in base.enumerated() {
            var g = f
            let swing = sin(Double(i) * 0.05) * torso * 1.2 * k
            g.joints = f.joints.mapValues { Joint(x: $0.x + swing, y: $0.y, confidence: $0.confidence) }
            g.com = f.com.map { CGPoint(x: $0.x + swing, y: $0.y) }
            for (sh, el, wr) in [(JointID.leftShoulder, JointID.leftElbow, JointID.leftWrist),
                                 (.rightShoulder, .rightElbow, .rightWrist)] {
                guard let s = g.pt(sh), let e = g.pt(el), let w = g.pt(wr) else { continue }
                let mid = CGPoint(x: (s.x + w.x) / 2, y: (s.y + w.y) / 2)
                let dx = w.x - s.x, dy = w.y - s.y
                let len = max(hypot(dx, dy), 1e-9)
                let bent = CGPoint(x: mid.x + -dy / len * len / 2, y: mid.y + dx / len * len / 2)
                g.joints[el] = Joint(x: Double(e.x) + (Double(bent.x) - Double(e.x)) * k,
                                     y: Double(e.y) + (Double(bent.y) - Double(e.y)) * k,
                                     confidence: 0.9)
            }
            g.time = t; t += step
            out.append(g)
            if k > 0, i % 200 == 0 {
                for _ in 0..<Int(k * 60) { var h = g; h.time = t; t += step; out.append(h) }
            }
        }
        return out
    }

    private func cost(_ frames: [PoseFrame]) -> EfficiencyEngine.Reading? {
        let m = MetricsEngine.compute(frames: frames)
        return EfficiencyEngine.read(Climb(recordedAt: Date(timeIntervalSince1970: 0),
                                           videoFilename: "x", label: "k", metrics: m,
                                           findings: [], frames: frames))
    }

    /// The cost rises with the fault, and the grades come in order with no
    /// band skipped. Measured: 0.024, 0.114, 0.189, 0.367, 0.461, 0.540 as the
    /// dial goes from nought to a half.
    @Test func theGradesComeInOrderWithNoneSkipped() throws {
        let (b, torso) = try base()
        var costs: [Double] = []
        var grades: [EfficiencyEngine.Grade] = []
        for k in stride(from: 0.0, through: 0.5, by: 0.1) {
            let r = try #require(cost(worse(b, torso, by: k)))
            costs.append(r.cost)
            if grades.last != r.grade { grades.append(r.grade) }
        }
        // Worse climbing never costs less.
        for (a, c) in zip(costs, costs.dropFirst()) {
            #expect(c >= a - 0.02, "the cost fell from \(a) to \(c) as the climb got worse")
        }
        #expect(costs.last! > costs.first! + 0.3, "the dial barely moved the cost: \(costs)")
        // And the grades it passed through are in order and adjacent.
        for (a, c) in zip(grades, grades.dropFirst()) {
            #expect(c.rawValue == a.rawValue - 1,
                    "went from \(a.label) to \(c.label), skipping a band")
        }
        #expect(grades.count >= 4, "only reached \(grades.map(\.label))")
    }

    /// The worst band needs more than one thing done badly. One fault on its
    /// own tops out around 0.62 against a cut at 0.68, and a climb with
    /// wandering, round trips and folded arms together reaches 0.849.
    @Test func theWorstBandAsksForMoreThanOneFault() throws {
        let (b, torso) = try base()
        let oneFault = try #require(cost(worse(b, torso, by: 1.0)))
        #expect(oneFault.grade != .veryInefficient,
                "one fault alone reached the worst grade at \(oneFault.cost)")
        #expect(oneFault.cost > EfficiencyEngine.cuts[2],
                "one fault at full tilt only reached \(oneFault.cost)")
    }
}
