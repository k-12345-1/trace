import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// Six frames across a climb, so the grade can be held up against the
/// climbing it is a grade of.
enum Strip {
    static func run(_ name: String, out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let data = try Data(contentsOf: URL(fileURLWithPath: dir + name + ".json"))
        var frames = try JSONDecoder().decode([PoseFrame].self, from: data)
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let f = MetricsEngine.ascent(frames)
        guard let a = f.first?.time, let b = f.last?.time else { return }
        let digits = name.filter { $0.isNumber }
        let video = name == "realclimb" ? URL(fileURLWithPath: dir + "climber.mp4")
                                        : URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 900, height: 1600)

        var tiles: [NSImage] = []
        for k in 0..<6 {
            let t = a + (b - a) * Double(k) / 5
            guard let (cg, _) = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
            else { continue }
            tiles.append(NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)))
        }
        guard !tiles.isEmpty else { print("  \(name): no frames"); return }
        let h = 420.0
        let widths = tiles.map { h * $0.size.width / $0.size.height }
        let sheet = NSImage(size: NSSize(width: widths.reduce(0, +) + Double(tiles.count - 1) * 4, height: h))
        sheet.lockFocus()
        NSColor.white.setFill(); NSRect(x: 0, y: 0, width: sheet.size.width, height: h).fill()
        var x = 0.0
        for (i, t) in tiles.enumerated() {
            t.draw(in: NSRect(x: x, y: 0, width: widths[i], height: h))
            x += widths[i] + 4
        }
        sheet.unlockFocus()
        if let tiff = sheet.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try png.write(to: out.appendingPathComponent("strip-\(name).png"))
            print("  wrote strip-\(name).png")
        }
    }
}
