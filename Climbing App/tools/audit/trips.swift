import Foundation
import CoreGraphics

/// The round trips on one clip, with frames pulled from the footage at the
/// moment the body left, the furthest it got, and the moment it came back, so
/// the claim can be checked by eye rather than believed.
enum Trips {
    static func run(_ name: String, video: URL, out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let data = try Data(contentsOf: URL(fileURLWithPath: dir + name + ".json"))
        var frames = try JSONDecoder().decode([PoseFrame].self, from: data)
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let climbing = MetricsEngine.ascent(frames)
        guard let r = WasteEngine.read(frames: climbing) else { print("no reading"); return }
        print(String(format: "\n%@: %d round trip(s), %.2f of %.2f torso lengths wasted (%.0f%%)",
                     name, r.excursions.count, r.wasted, r.total, r.share * 100))
        let path = climbing.filter { $0.com != nil }
        let torso = MetricsEngine.medianTorso(path) ?? 1
        var shots: [(Double, String)] = []
        for (n, e) in r.excursions.enumerated() {
            // How far it actually got from where it came back to.
            let within = path.filter { $0.time >= e.start && $0.time <= e.end }
            let home = within.last?.com ?? .zero
            let peak = within.max { a, b in
                hypot(a.com!.x - home.x, a.com!.y - home.y) < hypot(b.com!.x - home.x, b.com!.y - home.y)
            }
            let amp = peak.map { hypot($0.com!.x - home.x, $0.com!.y - home.y) / torso } ?? 0
            print(String(format: "  trip %d: %.2f to %.2fs (%.2fs), travelled %.2f torsos, got %.2f torsos from home at %.2fs",
                         n + 1, e.start, e.end, e.duration, e.travel, amp, peak?.time ?? 0))
            shots.append((e.start, "trip\(n + 1)-left"))
            if let p = peak { shots.append((p.time, "trip\(n + 1)-furthest")) }
            shots.append((e.end, "trip\(n + 1)-back"))
        }
        guard !shots.isEmpty else { return }
        try await Frames.draw(video: video, frames: frames, at: shots, to: out, tag: name)
        print("  wrote \(shots.count) frames")
    }
}
