import Foundation
import CoreGraphics

/// Is a planted foot a planted foot at any frame rate?
///
/// The plant test asks for the worst distance from the middle of a window to
/// anything inside it. More frames in the same window means more samples, so
/// the worst gets worse: the same foot, filmed at a higher rate, reads as
/// less planted. The stored fixtures are decimated to about twelve frames a
/// second and the tracker produces about seventy, so the fixtures have been
/// hiding this.
enum Plant {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing AppTests/Fixtures/"
        let dir2 = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in names {
            let url = FileManager.default.fileExists(atPath: dir + name + ".json")
                ? URL(fileURLWithPath: dir + name + ".json") : URL(fileURLWithPath: dir2 + name + ".json")
            guard let data = try? Data(contentsOf: url),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            let f = MetricsEngine.ascent(frames)
            guard let torso = MetricsEngine.medianTorso(f) else { continue }
            let rate = Double(f.count) / max(0.001, (f.last?.time ?? 1) - (f.first?.time ?? 0))
            var plantedShare = 0.0, places = 0
            for ankle in [JointID.leftAnkle, JointID.rightAnkle] {
                let p = MetricsEngine.placements(of: ankle, in: f, torso: torso)
                places += p.count
                plantedShare += p.reduce(0.0) { $0 + ($1.end - $1.start) }
            }
            let span = (f.last?.time ?? 1) - (f.first?.time ?? 0)
            print(String(format: "  %-13@ %4d frames, %.0f fps, %d placements, feet settled for %.0f%% of two ankle-climbs, %d repositionings",
                         name, f.count, rate, places,
                         plantedShare / max(0.001, span * 2) * 100,
                         MetricsEngine.footAdjustmentTimes(frames: f).count))
        }
    }
}
