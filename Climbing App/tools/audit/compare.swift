import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// Two moments of one clip side by side, at full detail, for when the tracker
/// finds a body in one and nothing in the other and the climber looks the
/// same in both.
enum Compare {
    static func run(_ spec: String, out: URL) async throws {
        let p = spec.split(separator: ":").map(String.init)
        let name = p[0]
        let times = p[1].split(separator: ",").compactMap { Double($0) }
        let digits = name.filter { $0.isNumber }
        let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 2160, height: 3840)
        var tiles: [NSImage] = []
        for t in times {
            guard let (cg, _) = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
            else { continue }
            tiles.append(NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)))
        }
        guard !tiles.isEmpty else { print("  no frames"); return }
        let th = 900.0
        let tw = th * tiles[0].size.width / tiles[0].size.height
        let sheet = NSImage(size: NSSize(width: (tw + 6) * Double(tiles.count), height: th))
        sheet.lockFocus()
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: sheet.size.width, height: th).fill()
        for (i, t) in tiles.enumerated() {
            t.draw(in: NSRect(x: (tw + 6) * Double(i), y: 0, width: tw, height: th))
        }
        sheet.unlockFocus()
        if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
           let png = r.representation(using: .png, properties: [:]) {
            try png.write(to: out.appendingPathComponent("cmp-\(name).png"))
            print("  wrote cmp-\(name).png at \(times)")
        }
    }
}
