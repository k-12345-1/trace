import Foundation
import CoreGraphics

/// What WasteEngine actually reports, excursion by excursion, as opposed to
/// what a relaxed enumeration turns up.
enum TripReport {
    static func run(_ names: [String]) {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        for name in names {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
                  var frames = try? JSONDecoder().decode([PoseFrame].self, from: data) else { continue }
            frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
                PoseTracker.rejectingImpossibleMoves(frames)))
            guard let r = WasteEngine.read(frames: MetricsEngine.ascent(frames)) else {
                print("  \(name): unreadable"); continue
            }
            print(String(format: "  %-11@ %d excursion(s), %.0f%% of travel", name,
                         r.excursions.count, r.share * 100))
            for e in r.excursions {
                print(String(format: "      %.2f-%.2fs  travelled %.2f", e.start, e.end, e.travel))
            }
        }
    }
}
