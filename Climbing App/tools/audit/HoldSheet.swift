import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// A contact sheet of one route's holds, each cropped to its own cell.
///
/// Hold types have never been scored because nothing in this project says what
/// any hold is. Labelling them off a wall photograph does not work: the holds
/// are small in frame and the thing being judged is shape, which needs to be
/// looked at closely. So each hold is cropped and laid out in a grid, in index
/// order, and the label is written against the grid.
///
/// The holds come from the path the app uses, a colour sampled around a tap,
/// not from the fixed palette the other probes feed it. The palette finds
/// slivers of a hold rather than the hold, and a sliver's shape is not the
/// hold's shape, so a type scored on palette boxes would be scoring noise.
enum HoldSheet {
    static let columns = 6
    static let cell = 190

    /// The tap, found rather than guessed: the palette locates the route's
    /// biggest blob, and its centre is where a climber would plausibly tap.
    static func tap(_ img: CGImage, _ want: String) -> CGPoint? {
        guard let hex = WallOutline.palette[want] else { return nil }
        let target = Lab(r: UInt8((hex >> 16) & 0xFF), g: UInt8((hex >> 8) & 0xFF), b: UInt8(hex & 0xFF))
        let holds = RouteScanner.detectHolds(in: img, color: target, tolerance: 30)
        guard let big = holds.max(by: { $0.rect.width * $0.rect.height < $1.rect.width * $1.rect.height })
        else { return nil }
        return CGPoint(x: big.rect.midX, y: big.rect.midY)
    }

    static func run(_ names: [String]) {
        let spec = (names.first ?? "wall4:pink").split(separator: ":").map(String.init)
        let wall = spec[0], want = spec.count > 1 ? spec[1] : "pink"
        guard let img = WallOutline.image(wall) else { print("no image \(wall)"); return }
        // An explicit tap where one is given: wall:colour:x:y. The automatic
        // one takes the palette's biggest blob, which is only a hold if the
        // palette colour is near the route's, and on wall4's pink it lands on
        // two merged chips and samples the grey wall between them.
        let t: CGPoint
        if spec.count > 3, let x = Double(spec[2]), let y = Double(spec[3]) {
            t = CGPoint(x: x, y: y)
        } else if let found = tap(img, want) {
            t = found
        } else { print("\(wall):\(want) no tap"); return }
        let (holds, hex) = RouteScanner.detectHolds(in: img, sample: t)
        guard !holds.isEmpty else { print("\(wall):\(want) nothing"); return }
        cached = []

        // The classifier's own answer, so the sheet can be scored against the
        // label without a second run that might see different holds.
        let lab = Lab(r: UInt8((UInt32(hex.dropFirst(), radix: 16) ?? 0 >> 16) & 0xFF),
                      g: 0, b: 0)
        _ = lab
        let W = img.width, H = img.height
        let rows = (holds.count + columns - 1) / columns
        guard let ctx = CGContext(data: nil, width: columns * cell, height: rows * cell,
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        ctx.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: columns * cell, height: rows * cell))

        // The biggest hold fills its cell; every other is drawn to the same
        // scale and so takes the fraction of a cell it deserves.
        let widest = holds.map { h -> Double in
            let pad = max(h.rect.width, h.rect.height) * 0.35
            return max((h.rect.width + pad * 2) * Double(W), (h.rect.height + pad * 2) * Double(H))
        }.max() ?? 1
        let shared = Double(cell - 8) / widest

        print("\(wall):\(want) tapped \(String(format: "%.3f,%.3f", t.x, t.y)) colour \(hex), \(holds.count) holds")
        print("sheet reads left to right, top to bottom, index 0 first")
        for (i, h) in holds.enumerated() {
            let r = h.rect
            // A margin, so the hold is seen in its setting rather than cut to
            // its own bounding box, which hides whether it has a lip.
            let pad = max(r.width, r.height) * 0.35
            let px = CGRect(x: (r.minX - pad) * Double(W), y: (r.minY - pad) * Double(H),
                            width: (r.width + pad * 2) * Double(W),
                            height: (r.height + pad * 2) * Double(H))
                .intersection(CGRect(x: 0, y: 0, width: Double(W), height: Double(H)))
            guard let crop = img.cropping(to: px) else { continue }
            let col = i % columns, row = i / columns
            // Bottom-origin context, so row 0 is drawn at the top.
            let box = CGRect(x: Double(col * cell) + 4,
                             y: Double((rows - 1 - row) * cell) + 4,
                             width: Double(cell - 8), height: Double(cell - 8))
            // One scale for the whole sheet, so a hold's size on it is its
            // size on the wall. Fitting each crop to its own cell instead
            // makes every hold the same size on the page, which hides the one
            // feature that separates a crimp from a jug, and a label written
            // off such a sheet is a label written blind to scale.
            let s = min(shared, min(box.width / Double(crop.width),
                                    box.height / Double(crop.height)))
            let fit = CGRect(x: box.midX - Double(crop.width) * s / 2,
                             y: box.midY - Double(crop.height) * s / 2,
                             width: Double(crop.width) * s, height: Double(crop.height) * s)
            ctx.draw(crop, in: fit)
            // A tick in the corner marks index 0 of each row, so a long sheet
            // cannot be read off by one.
            if col == 0 {
                ctx.setFillColor(CGColor(red: 1, green: 0.85, blue: 0, alpha: 1))
                ctx.fill(CGRect(x: box.minX, y: box.minY, width: 6, height: 6))
            }
            print(String(format: "  %2d  row %d col %d   %.3fx%.3f  guess %@",
                         i, row, col, r.width, r.height,
                         (guessOf(holds, i, img, t) ?? "unread") as NSString))
        }
        // Writing on a thing means it is not a hold, and the app acts on that
        // before any of this: ScanScreen calls readTags and then
        // withoutStickers. This probe enters below that, so a route tag shows
        // up here as a hold. Report which boxes the text reader covers, so the
        // sheet can be read without counting the gym's own stickers as the
        // scanner's mistakes.
        let sem = DispatchSemaphore(value: 0)
        var text: [CGRect] = []
        Task {
            text = await RouteScanner.readTags(in: img).text
            sem.signal()
        }
        sem.wait()
        var tagged: [Int] = []
        for (i, h) in holds.enumerated() where text.contains(where: {
            $0.intersects(h.rect) &&
            $0.intersection(h.rect).width * $0.intersection(h.rect).height
                > h.rect.width * h.rect.height * 0.3
        }) { tagged.append(i) }
        print("  text reader found \(text.count) blocks of writing")
        for (i, h) in holds.enumerated() {
            let best = text.map { t -> Double in
                let o = t.intersection(h.rect)
                guard !o.isNull else { return 0 }
                return o.width * o.height / (h.rect.width * h.rect.height)
            }.max() ?? 0
            if best > 0.01 { print(String(format: "    hold %2d is %.0f%% covered by writing", i, best * 100)) }
        }
        print("  dropped at a 30%% overlap: \(tagged)")

        if let out = ctx.makeImage(),
           let dest = CGImageDestinationCreateWithURL(
               URL(fileURLWithPath: "/tmp/sheet_\(wall)_\(want).png") as CFURL,
               UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, out, nil); CGImageDestinationFinalize(dest)
        }
    }

    static var cached: [ClimbNotes.HoldType?] = []
    static func guessOf(_ holds: [RouteScanner.Hold], _ i: Int, _ img: CGImage, _ t: CGPoint) -> String? {
        if cached.count != holds.count {
            guard let bmp = Bitmap(img, targetWidth: RouteScanner.workingWidth) else { return nil }
            let sx = Int((Double(bmp.width) * t.x).rounded()), sy = Int((Double(bmp.height) * t.y).rounded())
            let target = bmp.averageLab(around: (sx, sy), radius: 2)
            let feats = HoldShapeEngine.features(of: holds.map(\.rect), colour: target, in: img)
            cached = feats.map { f in
                f.map { HoldShapeEngine.classify($0, prototypes: HoldShapeEngine.defaultPrototypes) }
            }
        }
        return cached.indices.contains(i) ? (cached[i]?.rawValue ?? "unread") : nil
    }
}
