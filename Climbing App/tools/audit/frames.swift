import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// Pulls the frame a finding points at out of the source clip and draws the
/// tracked skeleton on it, so the claim can be checked by eye.
enum Frames {
    static let bones: [(JointID, JointID)] = [
        (.leftShoulder, .rightShoulder), (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip), (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle)
    ]

    static func draw(video: URL, frames: [PoseFrame], at times: [(Double, String)],
                     to dir: URL, tag: String) async throws {
        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        gen.maximumSize = CGSize(width: 2160, height: 3840)

        for (t, label) in times {
            let (cg, _) = try await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
            let W = cg.width, H = cg.height
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H,
                                       bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                       isPlanar: false, colorSpaceName: .deviceRGB,
                                       bytesPerRow: 0, bitsPerPixel: 0)!
            let ctx = NSGraphicsContext(bitmapImageRep: rep)!
            NSGraphicsContext.current = ctx
            let c = ctx.cgContext
            c.draw(cg, in: CGRect(x: 0, y: 0, width: W, height: H))

            // The pose nearest that instant.
            guard let f = frames.min(by: { abs($0.time - t) < abs($1.time - t) }) else { continue }
            func at(_ id: JointID) -> CGPoint? {
                guard let p = f.joints[id], p.isUsable else { return nil }
                // Normalised, origin top left; this context is bottom left.
                return CGPoint(x: p.x * Double(W), y: (1 - p.y) * Double(H))
            }
            c.setLineWidth(9)
            c.setStrokeColor(NSColor.systemGreen.cgColor)
            for (a, b) in bones {
                guard let p = at(a), let q = at(b) else { continue }
                c.move(to: p); c.addLine(to: q); c.strokePath()
            }
            c.setFillColor(NSColor.systemYellow.cgColor)
            for id in JointID.allCases {
                guard let p = at(id) else { continue }
                c.fillEllipse(in: CGRect(x: p.x - 10, y: p.y - 10, width: 20, height: 20))
            }
            if let com = f.com {
                c.setFillColor(NSColor.systemRed.cgColor)
                let p = CGPoint(x: com.x * Double(W), y: (1 - com.y) * Double(H))
                c.fillEllipse(in: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18))
            }
            NSGraphicsContext.current = nil
            // Crop to the climber: filmed from the floor they are a small
            // part of a tall frame, and an angle cannot be judged at that size.
            var pts: [CGPoint] = []
            for id in JointID.allCases { if let p = at(id) { pts.append(p) } }
            var rep2 = rep
            if pts.count >= 6 {
                let xs = pts.map(\.x), ys = pts.map(\.y)
                let pad = max(xs.max()! - xs.min()!, ys.max()! - ys.min()!) * 0.45
                // cropping(to:) works in the image's own space, origin top
                // left, while these points are in the context's, origin
                // bottom left.
                let top = Double(H) - ys.max()! - pad
                let box = CGRect(x: max(0, xs.min()! - pad), y: max(0, top),
                                 width: min(Double(W), xs.max()! - xs.min()! + pad * 2),
                                 height: min(Double(H), ys.max()! - ys.min()! + pad * 2))
                if let whole = rep.cgImage?.cropping(to: box) {
                    rep2 = NSBitmapImageRep(cgImage: whole)
                }
            }
            let png = rep2.representation(using: .png, properties: [:])!
            let out = dir.appendingPathComponent("\(tag)-\(label).png")
            try png.write(to: out)
            print("    wrote \(out.lastPathComponent)  (pose at \(String(format: "%.2f", f.time))s)")
        }
    }
}
