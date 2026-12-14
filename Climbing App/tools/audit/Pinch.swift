import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Finds holds that are really two holds touching.
///
/// Connected-component labelling cannot tell one hold from two of the same
/// colour that touch, so a pair comes back as one blob with one box. Traced,
/// that blob is a peanut: somewhere around its outline two points far apart
/// along the loop are close together in space, and the chord between them
/// cuts it into two lumps. That chord is the waist.
enum Pinch {
    /// The waist, as indices into the outline, or nil when the shape has no
    /// neck worth cutting.
    static func waist(_ p: [CGPoint], minLobe: Double, maxNeck: Double) -> (Int, Int)? {
        let n = p.count
        guard n >= 12 else { return nil }
        let total = abs(area(p))
        guard total > 0 else { return nil }
        var best: (Int, Int, Double)?
        // Far apart along the loop, so a chord between neighbours does not
        // count as a neck.
        let apart = max(3, n / 6)
        for i in 0..<n {
            for k in apart...(n - apart) {
                let j = (i + k) % n
                guard j > i else { continue }
                let d = Double(hypot(p[i].x - p[j].x, p[i].y - p[j].y))
                let a = abs(area(Array(p[i...j])))
                let b = total - a
                guard min(a, b) >= minLobe * total else { continue }
                // The neck has to be narrow against the lumps it joins, or
                // every long hold is two holds.
                let lobe = sqrt(min(a, b))
                guard d <= maxNeck * lobe else { continue }
                if best == nil || d < best!.2 { best = (i, j, d) }
            }
        }
        guard let b = best else { return nil }
        return (b.0, b.1)
    }

    static func area(_ p: [CGPoint]) -> Double {
        guard p.count >= 3 else { return 0 }
        var s = 0.0
        for i in p.indices {
            let a = p[i], b = p[(i + 1) % p.count]
            s += a.x * b.y - b.x * a.y
        }
        return s / 2
    }

    static func run(_ names: [String]) {
        let spec = (names.first ?? "wall4:0.181:0.675").split(separator: ":").map(String.init)
        let wall = spec[0]
        let x = Double(spec.count > 1 ? spec[1] : "0.5") ?? 0.5
        let y = Double(spec.count > 2 ? spec[2] : "0.5") ?? 0.5
        let minLobe = Double(ProcessInfo.processInfo.environment["LOBE"] ?? "") ?? 0.30
        let maxNeck = Double(ProcessInfo.processInfo.environment["NECK"] ?? "") ?? 0.75
        guard let img = WallOutline.image(wall) else { print("no image"); return }
        let (holds, hex) = RouteScanner.detectHolds(in: img, sample: CGPoint(x: x, y: y))
        print("\(wall) \(hex): \(holds.count) holds, lobe \(minLobe) neck \(maxNeck)")

        let W = img.width, H = img.height
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        ctx.setLineJoin(.round)

        var pinched = 0
        for (i, h) in holds.enumerated() {
            let o = h.outline
            guard o.count >= 3 else { continue }
            let cut = waist(o, minLobe: minLobe, maxNeck: maxNeck)
            if cut != nil { pinched += 1 }
            let path = CGMutablePath()
            for (k, q) in o.enumerated() {
                let pt = CGPoint(x: q.x * Double(W), y: (1 - q.y) * Double(H))
                if k == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.9))
            ctx.setLineWidth(max(6, Double(W) / 170))
            ctx.strokePath()
            ctx.addPath(path)
            ctx.setStrokeColor(cut == nil
                ? CGColor(red: 0.1, green: 0.85, blue: 1, alpha: 1)
                : CGColor(red: 1, green: 0.1, blue: 0.1, alpha: 1))
            ctx.setLineWidth(max(3, Double(W) / 380))
            ctx.strokePath()
            if let (a, b) = cut {
                ctx.setStrokeColor(CGColor(red: 1, green: 0.9, blue: 0, alpha: 1))
                ctx.setLineWidth(max(4, Double(W) / 300))
                ctx.move(to: CGPoint(x: o[a].x * Double(W), y: (1 - o[a].y) * Double(H)))
                ctx.addLine(to: CGPoint(x: o[b].x * Double(W), y: (1 - o[b].y) * Double(H)))
                ctx.strokePath()
                print(String(format: "   hold %2d pinched at %.3f,%.3f", i, h.rect.midX, h.rect.midY))
            }
        }
        print("   \(pinched) of \(holds.count) holds have a waist")
        let out = "/tmp/pinch_\(wall)_\(hex.dropFirst()).png"
        if let made = ctx.makeImage(),
           let dest = CGImageDestinationCreateWithURL(
               URL(fileURLWithPath: out) as CFURL,
               UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, made, nil); CGImageDestinationFinalize(dest)
            print("   wrote \(out)")
        }
    }
}

/// Scores the waist detector against the merges labelled in holdtypes.json.
///
/// Three of its thirty-four holds are marked "merged". A splitter tuned by
/// eye on one wall will overfit; this is what says whether a setting finds
/// the merges without cutting holds that were never two.
enum PinchScore {
    static func run(_ names: [String]) {
        let p = "/Users/katierobinson/Desktop/climb-coach/Climbing App/Climbing AppTests/Fixtures/holdtypes.json"
        guard let data = FileManager.default.contents(atPath: p),
              let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let routes = top["routes"] as? [[String: Any]]
        else { print("no holdtypes.json"); return }

        print("lobe  neck   found  hit/3  false  of 31 sound")
        for lobe in [0.25, 0.30, 0.35, 0.40] {
            for neck in [0.65, 0.55, 0.50, 0.45, 0.40] {
                var hit = 0, wrong = 0, sound = 0, merged = 0
                for r in routes {
                    guard let tap = r["tap"] as? [Double], tap.count == 2,
                          let labels = r["holds"] as? [[String: Any]],
                          let img = WallOutline.image("wall4") else { continue }
                    let (holds, _) = RouteScanner.detectHolds(
                        in: img, sample: CGPoint(x: tap[0], y: tap[1]))
                    for (i, h) in holds.enumerated() {
                        let label = labels.first { ($0["i"] as? Int) == i }
                        let why = (label?["why"] as? String) ?? ""
                        let isMerged = why.hasPrefix("merged")
                        // A sticker or a hold cut off by the frame is neither
                        // a merge nor a sound hold: it is not this detector's
                        // business either way.
                        let skip = why.hasPrefix("sticker") || why.hasPrefix("edge")
                        if isMerged { merged += 1 } else if !skip { sound += 1 }
                        guard h.outline.count >= 3 else { continue }
                        let cut = Pinch.waist(h.outline, minLobe: lobe, maxNeck: neck) != nil
                        if cut && isMerged { hit += 1 }
                        if cut && !isMerged && !skip { wrong += 1 }
                    }
                }
                print(String(format: "%.2f  %.2f   %5d  %d/%d    %5d  of %d",
                             lobe, neck, hit + wrong, hit, merged, wrong, sound))
            }
        }
    }
}
