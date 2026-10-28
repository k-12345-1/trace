import Foundation
import AVFoundation
import Vision
import CoreGraphics
import AppKit

/// The fair version of the question: crop to where body pose says the wrist
/// is, blow it up, and ask Vision for the fingers there.
///
/// A whole 4K frame of a gym gives the hand a hundredth of the picture, and no
/// detector is expected to work on that. Body pose already hands us the wrist,
/// so a real implementation would cut a box around it and look inside. If that
/// works, grip can be measured and the screen is wrong to say it cannot.
enum Hands2 {
    static func run(_ name: String, video: URL, boxTorsos: Double, upscale: Int) async throws {
        let dir = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/"
        let data = try Data(contentsOf: URL(fileURLWithPath: dir + name + ".json"))
        var frames = try JSONDecoder().decode([PoseFrame].self, from: data)
        frames = PoseTracker.smooth(PoseTracker.stabilizeIsolatedJoints(
            PoseTracker.rejectingImpossibleMoves(frames)))
        let tracked = MetricsEngine.ascent(frames).filter { $0.meanConfidence > 0 }
        guard let torso = MetricsEngine.medianTorso(tracked), torso > 0.001 else { return }

        let asset = AVURLAsset(url: video)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero

        var tried = 0, found = 0
        var tipConf: [Double] = []
        var handPx: [Double] = []
        // A sample good enough to call a grip on: the hand found, and the
        // four last knuckles plus their fingertips all above the bar, because
        // a half crimp and a full crimp differ at exactly those joints.
        var usableSamples = 0
        let bar = 0.5
        // Every half second of the ascent, both wrists.
        var next = tracked.first?.time ?? 0
        for f in tracked {
            guard f.time >= next else { continue }
            next = f.time + 0.5
            guard let (cg, _) = try? await gen.image(at: CMTime(seconds: f.time, preferredTimescale: 600))
            else { continue }
            let W = Double(cg.width), H = Double(cg.height)
            for id in [JointID.leftWrist, JointID.rightWrist] {
                guard let j = f.joints[id], j.confidence >= 0.25 else { continue }
                let half = torso * boxTorsos / 2
                // Joints are normalised with y already flipped to top-left;
                // cropping is top-left too, so no second flip here.
                let x = (j.x - half) * W, y = (j.y - half) * H
                let side = half * 2 * min(W, H)
                let box = CGRect(x: x, y: y, width: half * 2 * W, height: half * 2 * H)
                    .integral.intersection(CGRect(x: 0, y: 0, width: W, height: H))
                guard box.width > 20, box.height > 20, let crop = cg.cropping(to: box) else { continue }
                tried += 1
                // Blow it up, which is what gives a small hand enough pixels.
                let w = Int(box.width) * upscale, h = Int(box.height) * upscale
                guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                else { continue }
                ctx.interpolationQuality = .high
                ctx.draw(crop, in: CGRect(x: 0, y: 0, width: w, height: h))
                guard let big = ctx.makeImage() else { continue }

                let req = VNDetectHumanHandPoseRequest()
                req.maximumHandCount = 1
                try? VNImageRequestHandler(cgImage: big, options: [:]).perform([req])
                guard let o = req.results?.first else { continue }
                found += 1
                handPx.append(side * Double(upscale))
                if let pts = try? o.recognizedPoints(.all) {
                    let needed: [VNHumanHandPoseObservation.JointName] =
                        [.indexDIP, .middleDIP, .ringDIP, .littleDIP,
                         .indexTip, .middleTip, .ringTip, .littleTip, .wrist]
                    var allGood = true
                    for key in needed {
                        let c = Double(pts[key]?.confidence ?? 0)
                        if [.indexDIP, .middleDIP, .ringDIP, .littleDIP].contains(key) {
                            tipConf.append(c)
                        }
                        if c < bar { allGood = false }
                    }
                    if allGood { usableSamples += 1 }
                }
            }
        }
        func med(_ a: [Double]) -> Double { a.isEmpty ? 0 : a.sorted()[a.count / 2] }
        print(String(format: "  %-11@ %3d wrist samples, hand found %3d (%2.0f%%), every joint a grip needs above %.1f in %3d (%2.0f%%)",
                     name, tried, found, Double(found) / Double(max(1, tried)) * 100,
                     bar, usableSamples, Double(usableSamples) / Double(max(1, tried)) * 100))
    }
}
