import Foundation

/// Two different numbers that have been doing one job.
///
/// `ReachEngine.read` answers "which hand moves are big enough to attribute a
/// body-versus-arm share to", and returns nothing at all below a minimum.
/// The foot finding asks it "how many hand moves did she make", which is the
/// other question. This prints both, per clip.
enum Moves {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        print("\n── hand landings against attributable reaches ──")
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(raw)))
            let f = MetricsEngine.ascent(raw).filter { $0.com != nil }
            guard let torso = MetricsEngine.medianTorso(f), torso > 0.01 else { continue }
            let landings = [JointID.leftWrist, .rightWrist]
                .map { ReachEngine.settles(of: $0, in: f, torso: torso).count }
                .reduce(0, +)
            let reaches = ReachEngine.read(frames: f)?.reaches.count
            let d = (f.last?.time ?? 0) - (f.first?.time ?? 0)
            print(String(format: "  %-11@ %5.1fs   landings %2d (%.1fs each)   attributable %@",
                         name, d, landings, landings > 0 ? d / Double(landings) : -1,
                         reaches.map { "\($0)" } ?? "nil, so the finding falls back to the clock"))
        }
    }
}
