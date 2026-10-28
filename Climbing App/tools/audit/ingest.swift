import Foundation

/// Track a video into a fixture, the way the app does when a climb is imported.
enum Ingest {
    static func run(_ video: URL, to out: URL) async throws {
        print("tracking \(video.lastPathComponent)...")
        var last = -1
        let frames = try await PoseTracker.track(url: video) { p in
            let pct = Int(p * 100)
            if pct / 10 != last { last = pct / 10; FileHandle.standardError.write("  \(pct)%\n".data(using: .utf8)!) }
        }
        let data = try JSONEncoder().encode(frames)
        try data.write(to: out)
        print("wrote \(out.lastPathComponent): \(frames.count) frames, \(data.count) bytes")

        let cleaned = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let m = MetricsEngine.compute(frames: cleaned)
        print(String(format: "  %.1fs, tracking %.2f, trustworthy=%@",
                     m.duration, m.trackingConfidence, m.isTrustworthy ? "yes" : "NO"))
    }
}
