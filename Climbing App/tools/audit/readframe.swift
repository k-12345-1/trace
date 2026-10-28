import Foundation
import AVFoundation
import CoreGraphics
import AppKit

/// AVAssetImageGenerator will not open climber.mp4, but the tracker reads it
/// with AVAssetReader, so the frames are there. This pulls them that way.
enum ReadFrame {
    static func run(_ url: URL, at wanted: [Double], tag: String, out: URL) async throws {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            print("  no video track"); return
        }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings:
            [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { print("  output rejected"); return }
        reader.add(output)
        guard reader.startReading() else { print("  \(reader.error?.localizedDescription ?? "?")"); return }

        var remaining = wanted.sorted()
        let ctxq = CIContext()
        var count = 0
        var last = -1.0
        defer { print(String(format: "  read %d frames, last at %.2fs; reader status %d, %@",
                             count, last, reader.status.rawValue,
                             reader.error?.localizedDescription ?? "no error")) }
        while let sample = output.copyNextSampleBuffer() {
            count += 1
            last = max(last, CMSampleBufferGetPresentationTimeStamp(sample).seconds)
            if remaining.isEmpty { continue }
            let t = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            guard let want = remaining.first, t >= want else { continue }
            remaining.removeFirst()
            guard let buf = CMSampleBufferGetImageBuffer(sample) else { continue }
            let ci = CIImage(cvPixelBuffer: buf)
            guard let cg = ctxq.createCGImage(ci, from: ci.extent) else { continue }
            let rep = NSBitmapImageRep(cgImage: cg)
            if let png = rep.representation(using: .png, properties: [:]) {
                let f = out.appendingPathComponent(String(format: "%@-%.2f.png", tag, t))
                try? png.write(to: f)
                print(String(format: "  wrote %@ (%dx%d)", f.lastPathComponent, cg.width, cg.height))
            }
        }
    }
}
