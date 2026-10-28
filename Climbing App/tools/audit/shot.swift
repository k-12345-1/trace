import Foundation
import CoreGraphics

enum Shot {
    static func run(_ spec: String, out: URL) async throws {
        // name:t1,t2,t3
        let p = spec.split(separator: ":")
        let name = String(p[0])
        let ts = p[1].split(separator: ",").compactMap { Double($0) }
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let data = try Data(contentsOf: URL(fileURLWithPath: dir + name + ".json"))
        var frames = try JSONDecoder().decode([PoseFrame].self, from: data)
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let digits = name.filter { $0.isNumber }
        let video: URL
        switch name {
        case "realclimb": video = URL(fileURLWithPath: dir + "climber.mp4")
        case "sample0":
            video = URL(fileURLWithPath: NSHomeDirectory()
                        + "/Desktop/climb-coach/docs/sample/climb.mp4")
        default: video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        }
        try await Frames.draw(video: video, frames: frames,
                              at: ts.map { ($0, String(format: "still-%.2f", $0)) }, to: out, tag: name)
    }
}
