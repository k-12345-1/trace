import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// Grip is the one thing Trace does not measure, and the reason given is that
/// the fingers cannot be read often enough. That was measured with a detector
/// and never looked at with an eye, which is the same gap the flare had: a
/// claim about what a picture contains, settled without looking at the
/// picture.
///
/// This cuts a box around each wrist at the moments the hand is most likely
/// to be on a hold and blows it up, so a person can try to tell a half crimp
/// from a full one. If a person can, the limit is the detector. If a person
/// cannot, the limit is the hold being in the way, and the screen is right.
enum HandLook {
    static func run(_ name: String, times: [Double], out: URL) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + name + ".json")),
              var raw = try? JSONDecoder().decode([PoseFrame].self, from: data) else { return }
        raw = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(raw)))
        let tracked = MetricsEngine.ascent(raw).filter { $0.meanConfidence > 0 }
        guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.001 else { return }

        let digits = name.filter { $0.isNumber }
        let video = URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/IMG_\(digits).mov")
        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 4096, height: 4096)

        var tiles: [NSImage] = []
        for t in times {
            guard let f = tracked.min(by: { abs($0.time - t) < abs($1.time - t) }),
                  let (cg, _) = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
            else { continue }
            let W = Double(cg.width), H = Double(cg.height)
            for wrist in [JointID.leftWrist, JointID.rightWrist] {
                guard let p = f.pt(wrist) else { continue }
                // A box about one torso across, which on these clips is a
                // hand and the hold it is on and not much else.
                let half = torso * 0.55
                let box = CGRect(x: max(0, (p.x - half)) * W, y: max(0, (p.y - half)) * H,
                                 width: half * 2 * W, height: half * 2 * H)
                guard let crop = cg.cropping(to: box), crop.width > 20 else { continue }
                tiles.append(NSImage(cgImage: crop,
                                     size: NSSize(width: crop.width, height: crop.height)))
                print(String(format: "    %@ %@ at %.2fs: %d x %d pixels", name,
                             wrist == .leftWrist ? "left" : "right", f.time,
                             crop.width, crop.height))
            }
        }
        guard !tiles.isEmpty else { print("  \(name): nothing to show"); return }
        let th = 420.0
        let sheet = NSImage(size: NSSize(width: (th + 4) * Double(tiles.count), height: th))
        sheet.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: sheet.size.width, height: th).fill()
        for (i, t) in tiles.enumerated() {
            t.draw(in: NSRect(x: (th + 4) * Double(i), y: 0, width: th, height: th))
        }
        sheet.unlockFocus()
        if let tiff = sheet.tiffRepresentation, let r = NSBitmapImageRep(data: tiff),
           let png = r.representation(using: .png, properties: [:]) {
            try png.write(to: out.appendingPathComponent("hand-\(name).png"))
            print("  wrote hand-\(name).png")
        }
    }
}
