import Foundation
import AVFoundation
import Vision
import CoreGraphics

/// Can a phone on the floor see which way the fingers were arranged?
///
/// Trace says it cannot, and says so on the screen. That claim was made from
/// the shape of the API rather than from a measurement: body pose gives a
/// wrist and no fingers, so grip was written as guidance keyed to the hold
/// types the climber tagged. But Vision ships a hand pose request with
/// twenty-one landmarks, and whether it reaches a hand on a wall at bouldering
/// framing is a question with an answer.
///
/// Two things have to hold for grip to be measured rather than guessed: the
/// hand has to be found at all, often enough to be worth a sentence, and the
/// finger joints have to be confident enough to tell a bent knuckle from a
/// flat one.
enum Hands {
    static func run(_ name: String, video: URL, every: Double) async throws {
        let asset = AVURLAsset(url: video)
        let dur = try await asset.load(.duration).seconds
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero

        var sampled = 0, found = 0
        var confidences: [Double] = []
        var tipConfidences: [Double] = []
        var handSizes: [Double] = []

        var t = 0.0
        while t < dur {
            defer { t += every }
            guard let (cg, _) = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600))
            else { continue }
            sampled += 1
            let req = VNDetectHumanHandPoseRequest()
            req.maximumHandCount = 2
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            try? handler.perform([req])
            guard let obs = req.results, !obs.isEmpty else { continue }
            found += 1
            for o in obs {
                confidences.append(Double(o.confidence))
                guard let pts = try? o.recognizedPoints(.all) else { continue }
                // The joints a grip reading would need: the last knuckle of
                // each finger, which is what separates a half crimp from a
                // full one.
                for key in [VNHumanHandPoseObservation.JointName.indexDIP,
                            .middleDIP, .ringDIP, .littleDIP] {
                    if let p = pts[key] { tipConfidences.append(Double(p.confidence)) }
                }
                // How big the hand is in the picture, wrist to middle tip.
                if let w = pts[.wrist], let m = pts[.middleTip], w.confidence > 0, m.confidence > 0 {
                    handSizes.append(hypot(Double(w.location.x - m.location.x),
                                           Double(w.location.y - m.location.y)))
                }
            }
        }
        func med(_ a: [Double]) -> Double { a.isEmpty ? 0 : a.sorted()[a.count / 2] }
        print(String(format: "  %-11@ %d frames sampled, a hand found in %d (%.0f%%)  hand confidence median %.2f  last-knuckle confidence median %.2f  hand height median %.3f of the frame",
                     name, sampled, found, Double(found) / Double(max(1, sampled)) * 100,
                     med(confidences), med(tipConfidences), med(handSizes)))
        let usable = tipConfidences.filter { $0 >= 0.5 }.count
        print(String(format: "      last-knuckle readings at or above 0.5 confidence: %d of %d (%.0f%%)",
                     usable, tipConfidences.count,
                     Double(usable) / Double(max(1, tipConfidences.count)) * 100))
    }
}
