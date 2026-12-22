import Foundation
import CoreGraphics
import CoreVideo
import Vision

/// The edge of the thing bolted to the wall, whatever colour it has worn to.
///
/// The scan finds a hold by its colour and traces it by its colour, and
/// chalk is the wall's colour. Every chalked lip, dusted slope and worn face
/// came back bitten off, and each rule that took one back gave another away,
/// because a pixel of chalk on a hold and a pixel of chalk on the wall are
/// the same pixel. Vision's subject lifting asks the other question, where
/// an object stops, and does not read the colour at all. So the scan still
/// says which holds are the route, and this says what shape they are.
///
/// Where Vision cannot run, which in the simulator it cannot, or finds
/// nothing it can be sure of, the hold keeps the outline it came with.
enum HoldEdgeEngine {
    /// How much wall to leave round the hold, as a share of its longer side.
    /// Tried in turn until the shape stops short of the crop's edge: the scan
    /// may have found only a corner of a hold several times the size.
    static let margins = [0.3, 0.6, 1.0, 2.0, 3.5]
    /// The longer side of the grid a crop is read on.
    static let grid = 320
    /// A shape running along the crop's edge for more than this, against the
    /// square root of its size, goes on past it.
    static let edgeRun = 0.05
    /// The shape has to be the hold it was asked about: this much of the
    /// scan's hold inside it, and no more than this many times its size.
    static let covers = 0.5
    /// The black slopers on the fourth traced wall are chalked all over, and
    /// the scan has a tenth of them.
    static let grows = 12.0
    /// A cell this far round the wheel from the route's colour, in radians,
    /// is some other plastic, or a sticker. Shade turns a pink hold's hue by
    /// 0.6, so it is well past that.
    static let otherHue = 1.0
    /// Below this chroma a cell has no hue to go by: chalk, gloss, black.
    static let hueFloor = 20.0
    /// Two holds that touch meet at a neck. This is how wide it may be,
    /// against the thinner of the two, and still be a neck. On the four
    /// traced walls holds that touch came out at 0.75 and under, and pieces
    /// of one hold at 0.9 and over.
    static let neck = 0.8
    /// A neighbour smaller than this share of the shape is a scrap of it.
    static let scrap = 0.12
    /// Two corners turning in by this many degrees, with a line between them
    /// short against the way round, are where one hold meets another when two
    /// of these three hold: a crease along the line, a very short line, and
    /// very sharp corners. A hold with a waist has one.
    static let corner = 48.0, across = 0.38
    static let crease = 0.7, narrow = 0.2, sharp = 65.0

    /// A yes or no for every cell of a crop.
    struct Mask {
        var on: [Bool]
        let width: Int, height: Int
        var count: Int { on.reduce(0) { $0 + ($1 ? 1 : 0) } }
        func shared(with o: Mask) -> Int { zip(on, o.on).reduce(0) { $0 + ($1.0 && $1.1 ? 1 : 0) } }
    }

    /// The holds, each with the outline of the object it is on.
    /// - Parameters:
    ///   - rough: the same holds in the same order, as the scan first had them.
    ///   - others: the other routes' holds, so a shape that takes in a
    ///     neighbour is cut from it.
    ///   - text: where the photograph has writing, from `readTags`. A
    ///     sticker stuck half on a hold lifts off the wall with it.
    static func lifted(_ holds: [RouteScanner.Hold], from rough: [RouteScanner.Hold] = [], color: Lab, others: [RouteScanner.Hold] = [],
                       text: [CGRect] = [], in image: CGImage) -> [RouteScanner.Hold] {
        var out: [RouteScanner.Hold] = [], more: [RouteScanner.Hold] = []
        let tag = tagRadius(text, in: image)
        for (i, hold) in holds.enumerated() {
            let near = holds.enumerated().filter { $0.offset != i }.map(\.element) + others
            // From the shape the scan found before the one its colour was
            // traced to: a trace that ran out over a panel has no object
            // under it, and a rough shape is still on the hold.
            // Nothing at all comes back for a tag the scan took for a hold.
            guard let first = i < rough.count ? lifts(rough[i], color: color, near: near, text: text, tag: tag, in: image) : [],
                  let all = first.isEmpty ? lifts(hold, color: color, near: near, text: text, tag: tag, in: image) : first else { continue }
            more += all.dropFirst()
            let new = all.first ?? hold
            // Two pieces of one hold both come back as the whole of it.
            if new.outline != hold.outline, out.contains(where: { same($0.rect, new.rect) }) { continue }
            out.append(new)
        }
        // What was cut off one hold is another of the route's, unless the
        // scan had it already.
        for h in more where !out.contains(where: { same($0.rect, h.rect) || inside(h.outline, $0.outline) || inside($0.outline, h.outline) })
            && !others.contains(where: { same($0.rect, h.rect) || inside($0.outline, h.outline) }) {
            out.append(h)
        }
        // And a piece too small to have been lifted from is inside one that
        // was. Only a lifted shape counts: colour outlines nest already.
        let before = Set(holds.map(\.outline))
        let whole = out.filter { !before.contains($0.outline) }
        let left = out.filter { h in
            !before.contains(h.outline) || h.outline.isEmpty || !whole.contains { inside(h.outline, $0.outline) }
        }
        // With its true edge found, a sticker the scan took for a hold is
        // plain to see.
        guard !whole.isEmpty, let bmp = Bitmap(image, targetWidth: HoldFinder.width) else { return left }
        let holds = left.filter { before.contains($0.outline) || HoldFinder.Look($0, in: bmp)?.isSticker != true }
        return holds.isEmpty ? left : holds
    }

    /// Whether nearly all of one outline lies within another.
    static func inside(_ a: [CGPoint], _ b: [CGPoint]) -> Bool {
        guard let last = b.last else { return false }
        let n = a.filter { p in
            var hit = false, q = last
            for v in b {
                if (v.y > p.y) != (q.y > p.y), p.x < (q.x - v.x) * (p.y - v.y) / (q.y - v.y) + v.x { hit.toggle() }
                q = v
            }
            return hit
        }.count
        return Double(n) >= 0.8 * Double(a.count)
    }

    private static func same(_ a: CGRect, _ b: CGRect) -> Bool {
        let o = a.intersection(b)
        guard !o.isNull else { return false }
        let shared = o.width * o.height
        return shared > 0.8 * (a.width * a.height + b.width * b.height - shared)
    }

    static func lift(_ hold: RouteScanner.Hold, color: Lab, near: [RouteScanner.Hold], text: [CGRect],
                     margins: [Double] = margins, in image: CGImage) -> RouteScanner.Hold? {
        lifts(hold, color: color, near: near, text: text, margins: margins, seams: false, in: image)?.first
    }

    /// The hold, and after it any others of its colour that it was one shape
    /// with. Empty when there is no object there to be sure of, and nil when
    /// what is there is a tag.
    /// - Parameters:
    ///   - tag: how big the wall's tags are, against its width.
    ///   - seams: whether to cut it from what it touches. Not when looking
    ///     for holds, where a volume would be cut into its faces.
    static func lifts(_ hold: RouteScanner.Hold, color: Lab, near: [RouteScanner.Hold], text: [CGRect], tag: Double? = nil,
                      margins: [Double] = margins, seams: Bool = true, in image: CGImage) -> [RouteScanner.Hold]? {
        guard hold.outline.count >= 3 else { return [] }
        let W = Double(image.width), H = Double(image.height)
        let side = max(hold.rect.width * W, hold.rect.height * H)
        // Whole objects first, and only then one that runs off the crop.
        for (margin, loose) in margins.map({ ($0, false) }) + (seams ? margins.map { ($0, true) } : []) {
            let crop = CGRect(x: hold.rect.minX * W, y: hold.rect.minY * H,
                              width: hold.rect.width * W, height: hold.rect.height * H)
                .insetBy(dx: -side * margin, dy: -side * margin).integral
                .intersection(CGRect(x: 0, y: 0, width: W, height: H))
            guard crop.width >= 8, crop.height >= 8, let cut = image.cropping(to: crop) else { return [] }
            let target = Int(Double(grid) * min(1, crop.width / crop.height))
            guard let bmp = Bitmap(cut, targetWidth: target) else { return [] }
            let w = bmp.width, h = bmp.height
            func local(_ p: CGPoint) -> CGPoint {
                CGPoint(x: (p.x * W - crop.minX) / crop.width * Double(w),
                        y: (p.y * H - crop.minY) / crop.height * Double(h))
            }
            var mine = drawn(hold.outline.map(local), width: w, height: h), size = mine.count
            // A wall is a hundred of these, and what each leaves behind is only
            // let go when the pool is: without one Vision stops answering
            // half way down.
            guard size > 0, var shape = autoreleasepool(invoking: { instance(in: cut, under: mine) }) else { continue }
            let open = (left: crop.minX > 1, top: crop.minY > 1, right: crop.maxX < W - 1, bottom: crop.maxY < H - 1)
            // Running off the crop may be the fault of what it touches, so
            // that is asked again once it has been cut from it.
            guard loose || !leaves(shape, open: open), Double(shape.shared(with: mine)) >= covers * Double(size) else { continue }
            if !seams, Double(shape.count) > grows * Double(size) { return [] }

            for t in text {
                let a = local(t.origin), b = local(CGPoint(x: t.maxX, y: t.maxY))
                let box = CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
                guard var r = sticker(round: box, in: bmp) else { continue }
                // No bigger than the wall's other tags, or it bites the hold.
                if let tag { r = min(r, 1.15 * tag * W / crop.width * Double(w)) }
                peel(&shape, x: box.midX, y: box.midY, r: r)
            }
            if let tag {
                let before = mine.shared(with: shape), tagged = shape
                untag(&shape, radius: tag * W / crop.width * Double(w), in: bmp)
                if 10 * mine.shared(with: shape) < before { return nil }
                // The scan's own shape may have had the tag in it too.
                if 10 * mine.shared(with: shape) > 3 * before {
                    for i in mine.on.indices where tagged.on[i] && !shape.on[i] { mine.on[i] = false }
                    size = mine.count
                }
            }
            guard peelOther(&shape, than: color, on: seams ? mine : nil, in: bmp) else {
                if seams { continue } else { return [] }
            }
            let around = near.filter { $0.outline.count >= 3 && $0.rect.intersects(
                CGRect(x: crop.minX / W, y: crop.minY / H, width: crop.width / W, height: crop.height / H)) }
                .map { drawn($0.outline.map(local), width: w, height: h) }
            shape = parted(shape, hold: mine, near: around)
            shape = piece(of: shape, under: mine)
            guard Double(shape.shared(with: mine)) >= covers * Double(size) else {
                if seams { continue } else { return [] }
            }
            for _ in 0..<(seams ? 6 : 0) {
                guard let seam = seam(in: shape, bmp) else { break }
                part(&shape, from: seam.0, to: seam.1)
            }
            let main = piece(of: shape, under: mine)
            guard !leaves(main, open: open) else { continue }
            guard Double(main.count) <= grows * Double(size) else { return [] }
            var rest = shape
            for i in rest.on.indices where main.on[i] { rest.on[i] = false }
            // A small hold on a big one is a small share of the two, so it is
            // held to the size of a hold and not to a share, and to being a
            // lump and not a sliver. Then it is the route's if the scan said
            // so or it is the route's colour.
            let others = pieces(of: rest).filter { p in
                guard !leaves(p, open: open) else { return false }
                let across = Double(p.count).squareRoot() / Double(w) * crop.width / W
                return across > HoldFinder.smallest && (2 * p.shared(with: mine) > p.count
                    || depths(p).max()! > 0.25 * Double(p.count).squareRoot() && middle(of: p, in: bmp).shadeDistance(to: color) < 22)
            }

            func back(_ p: CGPoint) -> CGPoint {
                CGPoint(x: (crop.minX + p.x * crop.width) / W, y: (crop.minY + p.y * crop.height) / H)
            }
            func made(_ m: Mask, _ new: RouteScanner.Hold) -> RouteScanner.Hold? {
                // Finer than the scan's own forty points, which cut the
                // corners off anything big.
                let traced = RouteScanner.outline(of: m.on, width: w, height: h, points: seams ? 90 : 40, blur: seams ? 3 : 6)
                guard traced.count >= 8, let x0 = traced.map(\.x).min(), let x1 = traced.map(\.x).max(),
                      let y0 = traced.map(\.y).min(), let y1 = traced.map(\.y).max() else { return nil }
                let lo = back(CGPoint(x: x0, y: y0)), hi = back(CGPoint(x: x1, y: y1))
                var new = new
                new.outline = traced.map(back)
                new.rect = CGRect(x: lo.x, y: lo.y, width: hi.x - lo.x, height: hi.y - lo.y)
                new.area = Double(m.count) / Double(w * h) * crop.width * crop.height / (W * H)
                return new
            }
            guard let own = made(main, hold) else { return [] }
            return [own] + others.compactMap { made($0, RouteScanner.Hold(rect: .zero, area: 0)) }
        }
        return []
    }

    // MARK: Tags

    /// The radius of the wall's tags, against the photograph's width. Every
    /// tag on a wall is the same disc, so the ones that could be read say how
    /// big the ones that could not are.
    static func tagRadius(_ text: [CGRect], in image: CGImage) -> Double? {
        guard !text.isEmpty, let bmp = Bitmap(image, targetWidth: HoldFinder.width) else { return nil }
        let w = Double(bmp.width), h = Double(bmp.height)
        let all = text.filter { $0.width < 0.06 }.compactMap {
            sticker(round: CGRect(x: $0.minX * w, y: $0.minY * h, width: $0.width * w, height: $0.height * h), in: bmp)
        }.sorted()
        // One bit of writing is as likely a poster as a tag.
        return all.count < 3 ? nil : all[all.count / 2] / w
    }

    /// Tags taken off a shape by their look, for the ones too small or too
    /// tilted to read: a circle the size of the wall's tags lying along the
    /// shape's edge, one bright colour there or white, with print in it.
    static func untag(_ m: inout Mask, radius: Double, in bmp: Bitmap) {
        guard radius >= 5 else { return }
        let w = m.width, h = m.height
        let turns = (0..<64).map { (cos(Double($0) / 32 * .pi), sin(Double($0) / 32 * .pi)) }
        for _ in 0..<4 {
            let depth = depths(m)
            var best: (score: Double, x: Int, y: Int, r: Double, face: Lab)?
            for i in m.on.indices where depth[i] > 0.78 * radius && depth[i] < 1.25 * radius {
                let x = i % w, y = i / w, r = depth[i]
                func at(_ t: (Double, Double), _ r: Double) -> Int? {
                    let px = Int((Double(x) + 0.5 + r * t.0).rounded(.down)), py = Int((Double(y) + 0.5 + r * t.1).rounded(.down))
                    return px >= 0 && py >= 0 && px < w && py < h ? py * w + px : nil
                }
                let open = turns.filter { t in at(t, r + 1.5).map { !m.on[$0] } ?? true }
                guard open.count >= 20 else { continue }
                let rim = open.compactMap { at($0, 0.84 * r) }.map(bmp.lab(at:))
                guard !rim.isEmpty else { continue }
                let face = HoldFinder.middle(rim)
                // White has to show more of its edge, as chalk is white too.
                guard hypot(face.a, face.b) > 25 || face.l > 88 && open.count >= 36 else { continue }
                let even = Double(rim.filter { $0.distance(to: face) < 16 }.count) / Double(rim.count)
                guard even > 0.7 else { continue }
                // A tag's colour stops at its edge. A round hold's goes on.
                let past = turns.compactMap { at($0, 1.25 * r) }.filter { m.on[$0] && bmp.lab(at: $0).distance(to: face) < 20 }
                guard past.count < 10 else { continue }
                var all = 0, print = 0, light = 0, plain = 0
                let reach = Int(0.72 * r)
                for dy in -reach...reach { for dx in -reach...reach where dx * dx + dy * dy <= reach * reach {
                    guard x + dx >= 0, y + dy >= 0, x + dx < w, y + dy < h else { continue }
                    let c = bmp.lab(at: (y + dy) * w + x + dx)
                    all += 1
                    if c.distance(to: face) < 18 { plain += 1 }
                    else if isPrint(c, on: face) { print += 1; light += c.l > face.l ? 1 : 0 }
                } }
                let ink = Double(print) / Double(max(1, all))
                guard ink > 0.15, ink < 0.5, Double(max(light, print - light)) > 0.8 * Double(print), Double(plain) > 0.28 * Double(all) else { continue }
                let score = Double(open.count) / 64 + even
                if score > best?.score ?? 0 { best = (score, x, y, r, face) }
            }
            guard let tag = best else { return }
            // Only the tag's own colours go, as the hold may lie over part of
            // it: what is nearer the tag's colour than the hold's.
            let rest = m.on.indices.filter { m.on[$0] && hypot(Double($0 % w - tag.x), Double($0 / w - tag.y)) > tag.r + 3 }
            let hold = rest.isEmpty ? tag.face : HoldFinder.middle(rest.map(bmp.lab(at:)))
            for y in max(0, tag.y - Int(tag.r) - 3)..<min(h, tag.y + Int(tag.r) + 4) {
                for x in max(0, tag.x - Int(tag.r) - 3)..<min(w, tag.x + Int(tag.r) + 4) {
                    let d = hypot(Double(x - tag.x), Double(y - tag.y)), c = bmp.lab(at: y * w + x)
                    if d <= tag.r + 2.5, c.distance(to: tag.face) < max(20, c.distance(to: hold)) || d <= 0.8 * tag.r && isPrint(c, on: tag.face) {
                        m.on[y * w + x] = false
                    }
                }
            }
            m = opened(m, by: 2)
        }
    }

    /// Black or white against the face, with a little of the face's colour
    /// run into it.
    private static func isPrint(_ c: Lab, on face: Lab) -> Bool {
        abs(c.l - face.l) > 30 && hypot(c.a, c.b) < max(30, 0.65 * hypot(face.a, face.b))
    }

    /// The shape without anything thinner than twice this.
    static func opened(_ m: Mask, by r: Double) -> Mask {
        let deep = depths(m)
        let near = depths(Mask(on: deep.map { $0 <= r }, width: m.width, height: m.height), edge: false)
        var out = m
        for i in out.on.indices { out.on[i] = m.on[i] && near[i] <= r }
        return out
    }

    // MARK: Holds that touch

    /// Where one hold stops and the next begins, for two of a colour that lie
    /// against each other: the line between two corners that turn inwards.
    static func seam(in m: Mask, _ bmp: Bitmap) -> (CGPoint, CGPoint)? {
        let w = Double(m.width), h = Double(m.height)
        let line = RouteScanner.outline(of: m.on, width: m.width, height: m.height, points: 400, blur: 2)
            .map { CGPoint(x: $0.x * w, y: $0.y * h) }
        guard line.count >= 24 else { return nil }
        var run = [0.0]
        for i in line.indices { let q = line[(i + 1) % line.count]; run.append(run[i] + hypot(q.x - line[i].x, q.y - line[i].y)) }
        let n = 160, step = run.last! / Double(n)
        var k = 0
        let p = (0..<n).map { i -> CGPoint in
            let d = Double(i) * step
            while run[k + 1] < d { k += 1 }
            let a = line[k], b = line[(k + 1) % line.count], t = (d - run[k]) / max(1e-9, run[k + 1] - run[k])
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        let area = p.indices.reduce(0.0) { $0 + p[$1].x * p[($1 + 1) % n].y - p[($1 + 1) % n].x * p[$1].y }
        let turn = p.indices.map { i -> Double in
            let a = p[(i + n - 7) % n], b = p[i], c = p[(i + 7) % n]
            let u = CGPoint(x: b.x - a.x, y: b.y - a.y), v = CGPoint(x: c.x - b.x, y: c.y - b.y)
            return (area > 0 ? -1 : 1) * atan2(u.x * v.y - u.y * v.x, u.x * v.x + u.y * v.y) * 180 / .pi
        }
        let corners = p.indices.filter { i in turn[i] >= corner && (-5...5).allSatisfy { turn[(i + $0 + n) % n] <= turn[i] } }
        var best: (ratio: Double, a: CGPoint, b: CGPoint)?
        for (x, i) in corners.enumerated() { for j in corners[..<x] {
            let way = min(i - j, n - i + j), a = p[i], b = p[j], long = hypot(a.x - b.x, a.y - b.y)
            let ratio = long / (Double(way) * step)
            guard way >= 12, ratio < across, ratio < best?.ratio ?? 1, long > 0 else { continue }
            let normal = CGPoint(x: -(b.y - a.y) / long, y: (b.x - a.x) / long), reach = max(3, 0.12 * long)
            var within = 0, creased = 0
            for s in 0..<40 {
                let t = 0.08 + 0.84 * Double(s) / 39, q = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                let cell = min(m.height - 1, max(0, Int(q.y))) * m.width + min(m.width - 1, max(0, Int(q.x)))
                if m.on[cell] { within += 1 }
                let side = (0..<13).map { o -> Lab in
                    let off = reach * (Double(o) / 6 - 1)
                    return soft(bmp, q.x + normal.x * off, q.y + normal.y * off)
                }
                if zip(side, side.dropFirst()).contains(where: { $0.distance(to: $1) > 8 }) { creased += 1 }
            }
            guard within >= 38 else { continue }
            let signs = [Double(creased) >= crease * 40, ratio < narrow, min(turn[i], turn[j]) >= sharp]
            if signs.filter({ $0 }).count >= 2 { best = (ratio, a, b) }
        } }
        return best.map { ($0.a, $0.b) }
    }

    /// A cell and the eight round it, so that grain is not a crease.
    private static func soft(_ bmp: Bitmap, _ x: Double, _ y: Double) -> Lab {
        var l = 0.0, a = 0.0, b = 0.0
        for dy in -1...1 { for dx in -1...1 {
            let c = bmp.lab(at: min(bmp.height - 1, max(0, Int(y) + dy)) * bmp.width + min(bmp.width - 1, max(0, Int(x) + dx)))
            l += c.l; a += c.a; b += c.b
        } }
        return Lab(l: l / 9, a: a / 9, b: b / 9)
    }

    static func part(_ m: inout Mask, from a: CGPoint, to b: CGPoint) {
        let long = max(1, hypot(b.x - a.x, b.y - a.y)), dx = (b.x - a.x) / long, dy = (b.y - a.y) / long
        for s in stride(from: -4.0, through: long + 4, by: 0.5) {
            let x = Int(a.x + dx * s), y = Int(a.y + dy * s)
            // Two cells wide, so nothing gets through at a corner.
            for (ox, oy) in [(0, 0), (1, 0), (0, 1)] where x + ox >= 0 && y + oy >= 0 && x + ox < m.width && y + oy < m.height {
                m.on[(y + oy) * m.width + x + ox] = false
            }
        }
    }

    private static func middle(of m: Mask, in bmp: Bitmap) -> Lab {
        HoldFinder.middle(m.on.indices.filter { m.on[$0] }.map(bmp.lab(at:)))
    }

    /// The object in the crop that has the most of the hold in it.
    private static func instance(in cut: CGImage, under hold: Mask) -> Mask? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        guard (try? VNImageRequestHandler(cgImage: cut, orientation: .up).perform([request])) != nil,
              let found = request.results?.first else { return nil }
        let pb = found.instanceMask
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let mw = CVPixelBufferGetWidth(pb), mh = CVPixelBufferGetHeight(pb), row = CVPixelBufferGetBytesPerRow(pb)
        guard mw > 0, mh > 0, CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_OneComponent8,
              let base = CVPixelBufferGetBaseAddress(pb) else { return nil }
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        var labels = [UInt8](repeating: 0, count: hold.on.count), votes = [Int](repeating: 0, count: 256)
        for y in 0..<hold.height { for x in 0..<hold.width {
            let i = y * hold.width + x
            labels[i] = bytes[(2 * y + 1) * mh / (2 * hold.height) * row + (2 * x + 1) * mw / (2 * hold.width)]
            if hold.on[i], labels[i] > 0 { votes[Int(labels[i])] += 1 }
        } }
        guard let best = votes.indices.max(by: { votes[$0] < votes[$1] }), votes[best] > 0 else { return nil }
        return Mask(on: labels.map { $0 == UInt8(best) }, width: hold.width, height: hold.height)
    }

    /// Whether the shape runs along an edge of the crop with more picture
    /// beyond it.
    static func leaves(_ m: Mask, open: (left: Bool, top: Bool, right: Bool, bottom: Bool)) -> Bool {
        // Vision stops a cell or so short of the end of what it is given.
        let rim = min(3, m.width, m.height)
        func meets(_ cells: [Int]) -> Bool { cells.contains { m.on[$0] } }
        var run = 0
        for y in 0..<m.height {
            if open.left, meets((0..<rim).map { y * m.width + $0 }) { run += 1 }
            if open.right, meets((1...rim).map { (y + 1) * m.width - $0 }) { run += 1 }
        }
        for x in 0..<m.width {
            if open.top, meets((0..<rim).map { $0 * m.width + x }) { run += 1 }
            if open.bottom, meets((1...rim).map { (m.height - $0) * m.width + x }) { run += 1 }
        }
        return Double(run) > edgeRun * Double(m.count).squareRoot()
    }

    /// The radius of the disc a piece of writing is printed on: out from the
    /// writing for as long as the ring round it stays the disc's own colour.
    /// Nil when it never changes, which is writing on a hold or on the wall.
    static func sticker(round box: CGRect, in bmp: Bitmap) -> Double? {
        let big = max(box.width, box.height)
        guard big >= 4, box.midX > 0, box.midY > 0,
              box.midX < Double(bmp.width), box.midY < Double(bmp.height) else { return nil }
        func ring(_ r: Double) -> [Lab] {
            (0..<48).map { k in
                let a = Double(k) / 48 * 2 * .pi
                let x = min(bmp.width - 1, max(0, Int(box.midX + r * cos(a))))
                let y = min(bmp.height - 1, max(0, Int(box.midY + r * sin(a))))
                return bmp.lab(at: y * bmp.width + x)
            }
        }
        func middle(_ v: [Double]) -> Double { v.sorted()[v.count / 2] }
        let first = ring(big * 0.52)
        let face = Lab(l: middle(first.map(\.l)), a: middle(first.map(\.a)), b: middle(first.map(\.b)))
        var r = big * 0.5
        while r < big * 1.3 {
            if ring(r).filter({ $0.distance(to: face) < 16 }).count < 24 { return r + 1 }
            r += max(0.5, big * 0.03)
        }
        return nil
    }

    /// The disc taken off the shape, if it was on it.
    static func peel(_ m: inout Mask, x: Double, y: Double, r: Double) {
        var disc: [Int] = []
        for py in max(0, Int(y - r))...max(0, min(m.height - 1, Int(y + r))) {
            for px in max(0, Int(x - r))...max(0, min(m.width - 1, Int(x + r))) {
                let dx = Double(px) + 0.5 - x, dy = Double(py) + 0.5 - y
                if py < m.height, px < m.width, dx * dx + dy * dy <= r * r { disc.append(py * m.width + px) }
            }
        }
        guard Double(disc.filter { m.on[$0] }.count) > 0.3 * Double(disc.count) else { return }
        for i in disc { m.on[i] = false }
    }

    /// The cells of some other colour taken off the shape: a sticker whose
    /// writing was too tilted to read, a neighbour of another route. False
    /// when that is most of what colour it has, and the shape is not this
    /// route's at all. A black or white route has no hue to be other than.
    static func peelOther(_ m: inout Mask, than color: Lab, on mine: Mask? = nil, in bmp: Bitmap) -> Bool {
        guard hypot(color.a, color.b) >= hueFloor else { return true }
        let hue = atan2(color.b, color.a)
        var other: [Int] = [], own = 0
        for i in m.on.indices where m.on[i] {
            let c = bmp.lab(at: i)
            guard hypot(c.a, c.b) >= hueFloor else { continue }
            var turn = abs(atan2(c.b, c.a) - hue)
            if turn > .pi { turn = 2 * .pi - turn }
            if turn > otherHue { other.append(i) } else { own += 1 }
        }
        // By what the hold itself is, as what it touches may be bigger.
        if let mine, own <= other.count {
            let wrong = other.filter { mine.on[$0] }.count
            guard 4 * wrong < mine.count else { return false }
        } else { guard own > other.count else { return false } }
        for i in other { m.on[i] = false }
        return true
    }

    /// The hold's side of every neck between it and a neighbour.
    static func parted(_ shape: Mask, hold: Mask, near: [Mask]) -> Mask {
        let n = shape.count, w = shape.width
        let rivals = near.filter { o in
            let size = o.count
            return Double(size) > scrap * Double(n) && Double(shape.shared(with: o)) > 0.5 * Double(size)
                && Double(hold.shared(with: o)) < 0.5 * Double(size)
        }
        guard !rivals.isEmpty else { return shape }
        let depth = depths(shape)
        func deepest(_ m: Mask) -> Int? {
            m.on.indices.filter { m.on[$0] && depth[$0] > 0 }.max { depth[$0] < depth[$1] }
        }
        guard let me = deepest(hold) else { return shape }
        var out = shape
        for rival in rivals {
            guard let you = deepest(rival) else { continue }
            let line = neck * min(depth[me], depth[you])
            var owner = [UInt8](repeating: 0, count: depth.count)
            func core(_ start: Int, _ name: UInt8) -> [Int] {
                var seen = [start], next = 0
                owner[start] = name
                while next < seen.count {
                    for j in around(seen[next], w, shape.height) where owner[j] == 0 && depth[j] >= line {
                        owner[j] = name; seen.append(j)
                    }
                    next += 1
                }
                return seen
            }
            var front = core(me, 1)
            guard owner[you] == 0 else { continue }
            front += core(you, 2)
            // Out from both cores at once, so the line between them falls
            // where the two meet, which is the neck.
            var next = 0
            while next < front.count {
                for j in around(front[next], w, shape.height) where owner[j] == 0 && shape.on[j] {
                    owner[j] = owner[front[next]]; front.append(j)
                }
                next += 1
            }
            for i in out.on.indices where owner[i] == 2 { out.on[i] = false }
        }
        return out
    }

    /// The connected piece of the shape with the most of the hold in it.
    private static func piece(of m: Mask, under hold: Mask) -> Mask {
        pieces(of: m).max { $0.shared(with: hold) < $1.shared(with: hold) }
            ?? Mask(on: [Bool](repeating: false, count: m.on.count), width: m.width, height: m.height)
    }

    private static func pieces(of m: Mask) -> [Mask] {
        var seen = [Bool](repeating: false, count: m.on.count), out: [Mask] = []
        for s in m.on.indices where m.on[s] && !seen[s] {
            var all = [s], next = 0
            seen[s] = true
            while next < all.count {
                for j in around(all[next], m.width, m.height) where m.on[j] && !seen[j] { seen[j] = true; all.append(j) }
                next += 1
            }
            // A few cells are the ragged edge of a cut.
            guard all.count > 12 else { continue }
            var one = Mask(on: [Bool](repeating: false, count: m.on.count), width: m.width, height: m.height)
            for i in all { one.on[i] = true }
            out.append(one)
        }
        return out
    }

    /// How far each cell of the shape is from its edge, the end of the grid
    /// being one unless told otherwise.
    static func depths(_ m: Mask, edge: Bool = true) -> [Double] {
        let w = m.width, h = m.height, d = 2.0.squareRoot()
        var out = m.on.map { $0 ? Double.greatestFiniteMagnitude : 0 }
        func pull(_ x: Int, _ y: Int, _ by: [(Int, Int, Double)]) {
            for (dx, dy, c) in by {
                let nx = x + dx, ny = y + dy
                let v = nx < 0 || ny < 0 || nx >= w || ny >= h ? (edge ? 0 : .greatestFiniteMagnitude) : out[ny * w + nx]
                out[y * w + x] = min(out[y * w + x], v + c)
            }
        }
        for y in 0..<h { for x in 0..<w where m.on[y * w + x] { pull(x, y, [(-1, 0, 1), (0, -1, 1), (-1, -1, d), (1, -1, d)]) } }
        for y in (0..<h).reversed() { for x in (0..<w).reversed() where m.on[y * w + x] { pull(x, y, [(1, 0, 1), (0, 1, 1), (1, 1, d), (-1, 1, d)]) } }
        return out
    }

    static func around(_ i: Int, _ w: Int, _ h: Int) -> [Int] {
        let x = i % w, y = i / w
        var out: [Int] = []
        if x > 0 { out.append(i - 1) }
        if x < w - 1 { out.append(i + 1) }
        if y > 0 { out.append(i - w) }
        if y < h - 1 { out.append(i + w) }
        return out
    }

    /// A polygon, filled, on the crop's grid.
    static func drawn(_ points: [CGPoint], width: Int, height: Int) -> Mask {
        var bytes = [UInt8](repeating: 0, count: width * height)
        bytes.withUnsafeMutableBytes { raw in
            guard let c = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                    bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            // Core Graphics counts up from the bottom, the crop down from the top.
            c.translateBy(x: 0, y: CGFloat(height)); c.scaleBy(x: 1, y: -1)
            c.addLines(between: points); c.closePath()
            c.setFillColor(gray: 1, alpha: 1); c.fillPath()
        }
        return Mask(on: bytes.map { $0 > 127 }, width: width, height: height)
    }
}
