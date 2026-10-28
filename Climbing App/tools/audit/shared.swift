import Foundation
import CoreGraphics

/// How much travel is charged by both round trips and between moves.
///
/// Not the time overlap, which was the first estimate, but the travel
/// itself: the frame-to-frame steps that lie inside a reported excursion and
/// are also part of a counted move's detour. The detour of a move is spread
/// across its steps in proportion to how much each step strays from the
/// move's own straight line, which is the only way to attribute it.
enum Shared {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── travel charged twice, by round trips and by between moves ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let climbing = MetricsEngine.ascent(raw)
            let tracked = climbing.filter { $0.meanConfidence > 0 && $0.com != nil }
            guard let waste = WasteEngine.read(frames: climbing),
                  let moves = MoveEngine.read(frames: tracked),
                  let torso = MetricsEngine.medianTorso(tracked), torso > 0.01,
                  !waste.excursions.isEmpty else { continue }
            let path = tracked.compactMap { $0.com }, times = tracked.map(\.time)

            var sharedDetour = 0.0, allDetour = 0.0
            for m in moves.moves {
                allDetour += m.waste
                guard m.waste > 0 else { continue }
                // The move's steps, and how much of the move's path each is.
                var steps: [(t: Double, len: Double)] = []
                var total = 0.0
                for i in 1..<path.count where times[i] > m.start && times[i] <= m.end {
                    let d = hypot(path[i].x - path[i-1].x, path[i].y - path[i-1].y) / torso
                    steps.append((times[i], d)); total += d
                }
                guard total > 0 else { continue }
                // Attribute the move's detour across its steps by length, and
                // keep the part that falls inside an excursion.
                for s in steps where waste.excursions.contains(where: {
                    s.t >= $0.start && s.t <= $0.end
                }) {
                    sharedDetour += m.waste * s.len / total
                }
            }
            let wastedTravel = waste.excursions.reduce(0) { $0 + $1.travel }
            print(String(format: "  %-11@ round trips charge %.2f torsos, between moves %.2f, both charge %.2f",
                         name, wastedTravel, allDetour, sharedDetour))
            print(String(format: "               that is %.0f%% of the between-moves charge and %.0f%% of the round trip one",
                         allDetour > 0 ? sharedDetour / allDetour * 100 : 0,
                         wastedTravel > 0 ? sharedDetour / wastedTravel * 100 : 0))
        }
    }
}
