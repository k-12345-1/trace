import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Runs the scan the way ScanScreen runs it and reports which holds come back
/// marked start and finish.
///
/// Every piece of this existed already; none of it could fire, because
/// readTags returned nothing and a route with no stickers read has no start.
/// This is the check that it fires now.
enum StartFinish {
    static func run(_ names: [String]) {
        let walls = names.isEmpty
            ? ["wall2", "wall3", "wall4", "wall5", "wall6", "gymwall"] : names
        for wall in walls { one(wall, draw: names.count == 1) }
    }

    private static func one(_ wall: String, draw: Bool) {
        guard let img = WallOutline.image(wall) else { print("\(wall): no image"); return }
        let writing = waitFor { await RouteScanner.readTags(in: img) }
        let starts = writing.tags.filter { $0.kind == .start }.count
        let finishes = writing.tags.filter { $0.kind == .finish }.count
        print("\(wall): \(writing.text.count) blocks of writing, \(starts) start, \(finishes) finish")

        var swatches = RouteScanner.palette(in: img)
        swatches = RouteScanner.withoutStickers(swatches, text: writing.text)
        swatches = RouteScanner.splitSameColorRoutes(swatches, tags: writing.tags)

        var marked = 0
        for s in swatches.prefix(8) {
            let mine = s.holds.map(\.rect)
            let others = swatches.filter { $0.id != s.id }.flatMap { $0.holds.map(\.rect) }
            let st = CoverageEngine.startHolds(holds: mine, tags: writing.tags, others: others)
            let fi = CoverageEngine.finishHolds(holds: mine, tags: writing.tags, others: others)
            if !st.isEmpty || !fi.isEmpty { marked += 1 }
            let v = s.variant.map { " #\($0)" } ?? ""
            print("   \(s.hex)\(v)  \(mine.count) holds   start \(st)   finish \(fi)")
            if draw { shot(wall, img: img, holds: mine, starts: st, finishes: fi, hex: s.hex) }
        }
        print("   \(marked) of \(min(swatches.count, 8)) routes got a start or a finish")
    }

    /// The probe's main is synchronous; readTags is not.
    private static func waitFor<T>(_ work: @escaping () async -> T) -> T {
        let sem = DispatchSemaphore(value: 0)
        var out: T?
        Task { out = await work(); sem.signal() }
        sem.wait()
        return out!
    }

    private static func shot(_ wall: String, img: CGImage, holds: [CGRect],
                             starts: [Int], finishes: [Int], hex: String) {
        guard !starts.isEmpty || !finishes.isEmpty else { return }
        let W = img.width, H = img.height
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        ctx.setLineWidth(max(6, Double(W) / 200))
        for (i, r) in holds.enumerated() {
            let box = CGRect(x: r.minX * Double(W), y: (1 - r.maxY) * Double(H),
                             width: r.width * Double(W), height: r.height * Double(H))
            if starts.contains(i) {
                ctx.setStrokeColor(CGColor(red: 0.1, green: 0.9, blue: 0.2, alpha: 1))
            } else if finishes.contains(i) {
                ctx.setStrokeColor(CGColor(red: 1, green: 0.2, blue: 0.1, alpha: 1))
            } else {
                ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.5))
            }
            ctx.stroke(box.insetBy(dx: -6, dy: -6))
        }
        let out = "/tmp/sf_\(wall)_\(hex.dropFirst()).png"
        if let made = ctx.makeImage(),
           let dest = CGImageDestinationCreateWithURL(
               URL(fileURLWithPath: out) as CFURL,
               UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, made, nil); CGImageDestinationFinalize(dest)
            print("   wrote \(out) for \(hex)")
        }
    }
}
